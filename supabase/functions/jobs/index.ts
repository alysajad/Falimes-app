import { createClient } from "npm:@supabase/supabase-js@2";
import { deliverAdmissions } from "../_shared/admissions.ts";
import { runPrivacyJobs } from "../_shared/privacy.ts";
import { importPKCS8, SignJWT } from "npm:jose@5";

const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);
async function googleToken(
  account: { client_email: string; private_key: string },
) {
  const key = await importPKCS8(account.private_key, "RS256");
  const jwt = await new SignJWT({
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  }).setProtectedHeader({ alg: "RS256" }).setIssuer(account.client_email)
    .setAudience("https://oauth2.googleapis.com/token").setIssuedAt()
    .setExpirationTime("55m").sign(key);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!response.ok) throw Error("Google authentication failed.");
  return (await response.json()).access_token as string;
}
Deno.serve(async (req) => {
  const secret = Deno.env.get("WORKER_SECRET");
  if (!secret || req.headers.get("x-worker-secret") !== secret) {
    return new Response("Unauthorized", { status: 401 });
  }
  try {
    const admissions = await deliverAdmissions(db);
    const privacy = await runPrivacyJobs(db);
    // Abandoned uploads are not retained as business evidence.
    const { data: abandoned } = await db.from("attachments").select(
      "id,object_path",
    ).eq("status", "reserved").lt("expires_at", new Date().toISOString()).limit(
      50,
    );
    for (const a of abandoned ?? []) {
      const { error } = await db.storage.from("private-media").remove([
        a.object_path,
      ]);
      if (!error) {
        await db.from("attachments").update({ status: "deleted" }).eq(
          "id",
          a.id,
        );
      }
    }
    const accountText = Deno.env.get("FCM_SERVICE_ACCOUNT");
    if (!accountText) {
      return Response.json({
        ok: true,
        privacy,
        admissions,
        push: "not_configured",
        cleaned: abandoned?.length ?? 0,
      });
    }
    const account = JSON.parse(accountText);
    const access = await googleToken(account);
    const { data: batch, error } = await db.rpc("claim_delivery_batch");
    if (error) throw error;
    let delivered = 0;
    for (const job of batch ?? []) {
      const { data: n } = await db.from("notifications").select("*").eq(
        "id",
        job.notification_id,
      ).single();
      const { data: user } = await db.from("profiles").select("status").eq(
        "id",
        n?.user_id,
      ).single();
      const { data: tokens } = await db.from("device_tokens").select("token")
        .eq("user_id", n?.user_id);
      let success = true;
      if (n && user?.status === "active") {
        for (const t of tokens ?? []) {
          const response = await fetch(
            `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
            {
              method: "POST",
              headers: {
                Authorization: `Bearer ${access}`,
                "Content-Type": "application/json",
              },
              body: JSON.stringify({
                message: {
                  token: t.token,
                  notification: {
                    title: "Falimees",
                    body: "You have an update. Open the app to view it.",
                  },
                  data: { notification_id: n.id, record_id: n.record_id ?? "" },
                },
              }),
            },
          );
          if (!response.ok) {
            const result = await response.json();
            const invalid = result.error?.details?.some((
              x: { errorCode?: string },
            ) => x.errorCode === "UNREGISTERED");
            if (invalid) {
              await db.from("device_tokens").delete().eq("token", t.token);
            } else success = false;
          }
        }
      }
      if (success) {
        await db.from("delivery_outbox").update({
          delivered_at: new Date().toISOString(),
          last_error: null,
        }).eq("id", job.id);
        delivered++;
      } else {await db.from("delivery_outbox").update({
          last_error: "Push transport failed; retry scheduled.",
        }).eq("id", job.id);}
    }
    return Response.json({ ok: true, privacy, admissions, delivered });
  } catch (_) {
    return Response.json({
      error:
        "Worker failed. Inspect provider logs without logging private payloads.",
    }, { status: 500 });
  }
});
