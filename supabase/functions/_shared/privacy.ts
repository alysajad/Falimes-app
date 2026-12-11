import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

export async function finishDeletion(
  db: SupabaseClient,
  requestId: string,
  residentId: string,
) {
  const { error } = await db.auth.admin.deleteUser(residentId);
  if (error && error.status !== 404) {
    throw new Error(
      "Access was revoked. Auth erasure is pending; the worker will retry.",
    );
  }
  const { error: recordError } = await db.from("records").update({
    status: "completed",
    updated_at: new Date().toISOString(),
  }).eq("id", requestId);
  if (recordError) throw recordError;
  const { error: jobError } = await db.from("deletion_jobs").update({
    status: "completed",
  }).eq("request_id", requestId);
  if (jobError) throw jobError;
}

export async function runPrivacyJobs(db: SupabaseClient) {
  const { data: pending, error: pendingError } = await db.from("deletion_jobs")
    .select("*").neq("status", "completed").limit(10);
  if (pendingError) throw pendingError;
  let erased = 0;
  for (const job of pending ?? []) {
    try {
      await finishDeletion(db, job.request_id, job.resident_id);
      erased++;
    } catch (_) {
      /* Revoked access stays revoked. Retry on the next worker run. */
    }
  }
  const { data: removals, error: removalError } = await db.from(
    "deletion_manifest",
  ).select("*").eq("kind", "attachment").is("purged_at", null).limit(50);
  if (removalError) throw removalError;
  for (const m of removals ?? []) {
    const { error } = await db.storage.from("private-media").remove([
      m.object_path,
    ]);
    if (error) continue;
    await db.from("attachments").update({ status: "deleted" }).eq(
      "id",
      m.subject_id,
    );
    await db.from("deletion_manifest").update({
      purged_at: new Date().toISOString(),
    }).eq("id", m.id);
  }
  const { data: expired, error } = await db.rpc("expired_media_batch");
  if (error) throw error;
  let purged = 0;
  for (const a of expired ?? []) {
    // Manifest precedes deletion, so a backup restore must suppress this object even if interrupted.
    const { error: manifestError } = await db.from("deletion_manifest").upsert({
      subject_id: a.id,
      kind: "attachment",
      object_path: a.object_path,
      reason: "Retention expired",
    }, { onConflict: "subject_id,kind" });
    if (manifestError) throw manifestError;
    const { error: removeError } = await db.storage.from("private-media")
      .remove([a.object_path]);
    if (removeError) continue;
    const { error: updateError } = await db.from("attachments").update({
      status: "deleted",
    }).eq("id", a.id);
    if (updateError) throw updateError;
    await db.from("deletion_manifest").update({
      purged_at: new Date().toISOString(),
    }).eq("subject_id", a.id).eq("kind", "attachment");
    purged++;
  }
  const { error: redactError } = await db.rpc("run_retention_redaction");
  if (redactError) throw redactError;
  return { erased, purged };
}
