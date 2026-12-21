import { createClient } from "npm:@supabase/supabase-js@2";
import { Image } from "https://deno.land/x/imagescript@1.3.0/mod.ts";

import { finishDeletion } from "../_shared/privacy.ts";

const url = Deno.env.get("SUPABASE_URL")!;
const service = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});
function check(ok: unknown, message: string): asserts ok {
  if (!ok) throw new Error(message);
}
function cors(req: Request) {
  const origin = req.headers.get("origin") ?? "";
  const allowed = (Deno.env.get("ALLOWED_ORIGINS") ??
    "http://localhost:8080,http://127.0.0.1:8080").split(",").map((x) =>
      x.trim()
    );
  check(!origin || allowed.includes(origin), "Origin is not allowed.");
  return {
    "Access-Control-Allow-Origin": origin || allowed[0],
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
  };
}
async function body(req: Request) {
  const reader = req.body?.getReader();
  check(reader, "Request body required.");
  let size = 0;
  const chunks: Uint8Array[] = [];
  for (;;) {
    const chunk = await reader.read();
    if (chunk.done) break;
    size += chunk.value.length;
    check(size <= 500000, "Request too large.");
    chunks.push(chunk.value);
  }
  const bytes = new Uint8Array(size);
  let at = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, at);
    at += chunk.length;
  }
  return JSON.parse(new TextDecoder().decode(bytes));
}
function jpegDimensions(bytes: Uint8Array): [number, number] {
  check(bytes[0] === 255 && bytes[1] === 216, "Upload a JPEG image.");
  let i = 2;
  while (i + 8 < bytes.length) {
    check(bytes[i] === 255, "Invalid JPEG.");
    while (bytes[i] === 255) i++;
    const marker = bytes[i++];
    if (marker === 217 || marker === 218) break;
    if (marker === 1 || (marker >= 208 && marker <= 215)) continue;
    const length = (bytes[i] << 8) | bytes[i + 1];
    check(length >= 2 && i + length <= bytes.length, "Invalid JPEG segment.");
    if ([192, 193, 194].includes(marker)) {
      return [
        (bytes[i + 5] << 8) | bytes[i + 6],
        (bytes[i + 3] << 8) | bytes[i + 4],
      ];
    }
    i += length;
  }
  throw new Error("Unsupported JPEG encoding.");
}
function base64(bytes: Uint8Array) {
  let s = "";
  for (let i = 0; i < bytes.length; i += 8192) {
    s += String.fromCharCode(...bytes.subarray(i, i + 8192));
  }
  return btoa(s);
}

Deno.serve(async (req) => {
  let headers: Record<string, string> = { "Content-Type": "application/json" };
  try {
    headers = cors(req);
    if (req.method === "OPTIONS") {
      return new Response(null, { status: 204, headers });
    }
    check(req.method === "POST", "Use POST.");
    const input = await body(req);
    if (input.action === "apply") {
      const ip = req.headers.get("cf-connecting-ip") ??
        req.headers.get("x-forwarded-for")?.split(",")[0].trim() ?? "unknown";
      const { data, error } = await service.rpc("submit_application", {
        p: input,
        actor: null,
        source_key: ip.slice(0, 64),
      });
      if (error) {
        return Response.json({
          error: error.code === "P0001"
            ? error.message
            : "Check your application details and try again.",
        }, { headers });
      }
      return Response.json(data, { headers });
    }
    const authorization = req.headers.get("authorization") ?? "";
    check(authorization.startsWith("Bearer "), "Sign in first.");
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false },
    });
    const { data: auth, error: authError } = await caller.auth.getUser();
    check(!authError && auth.user, "Session expired. Sign in again.");
    const { data: role, error: roleError } = await caller.rpc("app_role");
    check(
      !roleError && ["resident", "manager", "admin"].includes(role),
      "Verified account and required MFA needed.",
    );

    if (input.action === "invite") {
      check(
        role === "admin" && ["manager", "admin"].includes(input.role),
        "Residents must apply for administrator approval.",
      );
      const { data: allowed } = await caller.rpc("is_staff", {
        pid: input.property_id,
      });
      check(allowed, "Property access denied.");
      check(
        typeof input.email === "string" &&
          /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(input.email) &&
          input.email.length <= 254,
        "Enter a valid email.",
      );
      check(
        typeof input.full_name === "string" &&
          input.full_name.trim().length >= 2,
        "Full name required.",
      );
      // Count daily invitations from midnight at the hostel (UTC+05:30).
      const offset = 330 * 60_000;
      const midnight = new Date(Date.now() + offset);
      midnight.setUTCHours(0, 0, 0, 0);
      midnight.setTime(midnight.getTime() - offset);
      const { count } = await service.from("audit_events").select("id", {
        count: "exact",
        head: true,
      }).eq("action", "user.invite").gte("created_at", midnight.toISOString());
      check(
        (count ?? 0) < 70,
        "Invitation allowance reached. Try tomorrow; capacity is reserved for account recovery.",
      );
      const { data: invitation, error } = await service.auth.admin
        .inviteUserByEmail(input.email.trim(), {
          redirectTo: Deno.env.get("APP_URL") ??
            "com.falimees.app://login-callback",
          data: { full_name: input.full_name.trim() },
        });
      check(!error && invitation.user, error?.message ?? "Invitation failed.");
      const { error: profileError } = await service.from("profiles").insert({
        id: invitation.user.id,
        email: input.email.trim(),
        full_name: input.full_name.trim(),
        role: input.role,
        property_id: input.property_id,
      });
      check(
        !profileError,
        "The invitation was sent but membership setup failed. An administrator must repair this account before access.",
      );
      if (input.role === "manager") {
        const { error: assignmentError } = await service.from(
          "manager_properties",
        ).insert({
          user_id: invitation.user.id,
          property_id: input.property_id,
        });
        check(
          !assignmentError,
          "Manager account created; property assignment needs administrator review.",
        );
      }
      await service.from("audit_events").insert({
        actor_id: auth.user.id,
        action: "user.invite",
        record_id: invitation.user.id,
        details: { role: input.role, property_id: input.property_id },
      });
      return Response.json({ ok: true, id: invitation.user.id }, { headers });
    }
    if (input.action === "upload") {
      check(
        typeof input.image === "string" && input.image.length <= 340000,
        "Image is too large.",
      );
      const bytes = Uint8Array.from(atob(input.image), (c) => c.charCodeAt(0));
      const [width, height] = jpegDimensions(bytes);
      check(
        width > 0 && height > 0 && width * height <= 20000000,
        "Image dimensions are too large.",
      );
      const image = await Image.decode(bytes);
      const cap = input.purpose === "identity"
        ? 250000
        : input.purpose === "avatar"
        ? 150000
        : 200000;
      let normalized = await image.encodeJPEG(85);
      for (let q = 75; normalized.length > cap && q >= 45; q -= 10) {
        normalized = await image.encodeJPEG(q);
      }
      check(
        normalized.length <= cap,
        "Crop the image and keep its text readable.",
      );
      const { data: reservation, error } = await caller.rpc(
        "reserve_attachment",
        {
          p_purpose: input.purpose,
          p_parent: input.parent_id,
          p_bytes: normalized.length,
        },
      );
      check(!error, error?.message ?? "Upload not allowed.");
      const { error: uploadError } = await service.storage.from("private-media")
        .upload(reservation.path, normalized, {
          contentType: "image/jpeg",
          upsert: false,
          cacheControl: "0",
        });
      if (uploadError) {
        await service.from("attachments").update({ status: "deleted" }).eq(
          "id",
          reservation.id,
        );
        throw new Error("Upload failed. Please retry.");
      }
      const { error: completeError } = await service.from("attachments").update(
        { status: "complete" },
      ).eq("id", reservation.id).eq("status", "reserved");
      check(
        !completeError,
        "Upload stored but confirmation failed. Contact administration.",
      );
      if (input.purpose === "identity") {
        await service.from("profiles").update({ identity_status: "pending" })
          .eq("id", auth.user.id);
      }
      await service.from("audit_events").insert({
        actor_id: auth.user.id,
        action: "attachment.upload",
        record_id: reservation.id,
      });
      return Response.json({ ok: true, id: reservation.id }, { headers });
    }
    if (input.action === "delete_account") {
      check(role === "admin", "Administrator MFA required.");
      const { data: resident, error } = await caller.rpc(
        "begin_account_deletion",
        { p_request: input.id, p_note: input.note },
      );
      check(!error, error?.message ?? "Deletion not permitted.");
      await finishDeletion(service, input.id, resident);
      return Response.json({ ok: true }, { headers });
    }
    if (input.action === "remove_media") {
      const { data: access, error } = await caller.rpc(
        "authorize_media_removal",
        { p_id: input.id, p_note: input.note },
      );
      check(!error, error?.message ?? "Removal not permitted.");
      const { error: removeError } = await service.storage.from("private-media")
        .remove([access.path]);
      check(!removeError, "Could not remove the file. Please retry.");
      const { error: updateError } = await service.from("deletion_manifest")
        .update({ purged_at: new Date().toISOString() }).eq(
          "subject_id",
          input.id,
        ).eq("kind", "attachment");
      check(!updateError, "Removal confirmation pending. Please retry.");
      return Response.json({ ok: true }, { headers });
    }
    if (input.action === "read_media") {
      const { data: access, error } = await caller.rpc("authorize_attachment", {
        p_id: input.id,
      });
      check(!error, error?.message ?? "Document access denied.");
      const { data: file, error: downloadError } = await service.storage.from(
        "private-media",
      ).download(access.path);
      check(!downloadError && file, "Document is unavailable.");
      return Response.json({
        image: base64(new Uint8Array(await file.arrayBuffer())),
      }, { headers });
    }
    throw new Error("Unknown operation.");
  } catch (error) {
    const message = error instanceof Error ? error.message : "Request failed.";
    return Response.json({ error: message }, { status: 400, headers });
  }
});
