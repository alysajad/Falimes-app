import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

type Mail = {
  id: string;
  kind: string;
  application_id: string;
  email: string;
  confirmed: boolean;
  token: string;
  reason: string;
  hostel: string;
  deadline: string | null;
};

async function message(db: SupabaseClient, m: Mail) {
  const reference = "Application " + m.application_id;
  const respond =
    "Open Falimees → Application code and paste this private code to respond or withdraw.\n" +
    m.token;
  const deadline = m.deadline
    ? new Date(m.deadline).toLocaleString("en-GB", {
      timeZone: "Asia/Kolkata",
      day: "2-digit",
      month: "2-digit",
      year: "numeric",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    }) + " IST"
    : "";
  let copy: string;
  switch (m.kind) {
    case "offered":
      copy = "A bed has opened up. Confirm interest before " + deadline +
        " to continue to admin review. You can also decline.\n" + respond;
      break;
    case "approved": {
      const { data, error } = await db.auth.admin.generateLink({
        type: m.confirmed ? "recovery" : "invite",
        email: m.email,
        options: { redirectTo: "com.falimees.app://login-callback" },
      });
      if (error || !data.user || !data.properties?.action_link) {
        throw Error("Invitation unavailable");
      }
      const bound = await db.rpc("bind_invitation", {
        aid: m.application_id,
        uid: data.user.id,
      });
      if (bound.error || !bound.data) throw Error("Membership unavailable");
      copy =
        "Approved! Your username is this email address. Open the link on the phone with Falimees installed and set your password. A bed request will be sent automatically to your manager.\n" +
        (deadline
          ? "Activate before " + deadline + " to keep your hold.\n"
          : "Your manager will confirm availability.\n") +
        data.properties.action_link + "\n\n" + respond;
      break;
    }
    case "rejected":
      copy = "Your application was declined. " + m.reason;
      break;
    case "waiting":
      copy =
        "You are on the waiting list. When a bed opens, you will have 24 hours to respond.\n" +
        respond;
      break;
    case "pending":
      copy =
        "Your application is awaiting administrator review. We will email the decision.\n" +
        respond;
      break;
    default:
      throw Error("Unknown message");
  }
  return m.hostel + " · Falimees\n" + reference + "\n\n" + copy;
}

// Runs independently of optional mobile push. The database claims jobs for ten
// minutes and invalidates mail for stale application states.
export async function deliverAdmissions(db: SupabaseClient) {
  const key = Deno.env.get("RESEND_API_KEY"),
    from = Deno.env.get("ADMISSIONS_FROM");
  // Claiming a message consumes a retry and starts its response window.
  if (!key?.trim() || !from?.trim()) {
    return { sent: 0, failed: 0, delivery: "not_configured" };
  }
  const batch = await db.rpc("process_admissions");
  if (batch.error) return { error: "queue unavailable" };
  let sent = 0, failed = 0;
  for (const m of batch.data as Mail[]) {
    try {
      const text = await message(db, m);
      const response = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: {
          Authorization: "Bearer " + key,
          "Content-Type": "application/json",
          "Idempotency-Key": "admission-" + m.id +
            (m.kind === "approved" ? "-" + crypto.randomUUID() : ""),
        },
        body: JSON.stringify({
          from,
          to: [m.email],
          subject: "Falimees · " +
            (m.kind === "offered"
              ? "A bed is available"
              : "Hostel application update"),
          text,
        }),
      });
      if (!response.ok) throw Error("Delivery unavailable");
      const result = await db.from("admission_mail").update({
        sent_at: new Date().toISOString(),
      }).eq("id", m.id);
      if (result.error) throw Error("Confirmation unavailable");
      sent++;
    } catch {
      failed++;
    }
  }
  return { sent, failed };
}
