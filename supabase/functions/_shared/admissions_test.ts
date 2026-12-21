import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { deliverAdmissions } from "./admissions.ts";

Deno.test("only bound invitations go out and failed mail remains retryable", async () => {
  const originalFetch = globalThis.fetch;
  const sent: string[] = [], linked: string[] = [], accepted: string[] = [];
  const cfg = {
    RESEND_API_KEY: "fixture",
    ADMISSIONS_FROM: "from@test.invalid",
  };
  const old = Object.fromEntries(
    Object.keys(cfg).map((k) => [k, Deno.env.get(k)]),
  );
  try {
    for (const [key, value] of Object.entries(cfg)) Deno.env.set(key, value);
    globalThis.fetch = (_url, init) => {
      const body = JSON.parse(String(init?.body));
      sent.push(body.text);
      return Promise.resolve(
        new Response(null, {
          status: body.to[0] === "fail@test.invalid" ? 503 : 200,
        }),
      );
    };
    const batch = [
      "offered",
      "approved",
      "approved",
      "approved",
      "rejected",
      "pending",
      "waiting",
    ].map((kind, i) => ({
      id: String(i),
      application_id: "ref-" + i,
      kind,
      email: i === 5 ? "fail@test.invalid" : i + "@test.invalid",
      confirmed: i === 2,
      deadline: "2027-01-01T00:00:00Z",
      hostel: "Garden House",
      token: "private-code",
      reason: "Move-in unavailable",
    }));
    const client = {
      rpc: (name: string, p: { aid: string }) => ({
        data: name === "process_admissions" ? batch : p.aid !== "ref-3",
      }),
      auth: {
        admin: {
          generateLink: (
            { type, options }: {
              type: string;
              options: { redirectTo: string };
            },
          ) => {
            linked.push(type + ":" + options.redirectTo);
            return {
              data: {
                user: { id: "user" },
                properties: { action_link: "https://fixture.invalid/invite" },
              },
            };
          },
        },
      },
      from: () => ({
        update: () => ({
          eq: (_k: string, id: string) => {
            accepted.push(id);
            return {};
          },
        }),
      }),
    } as unknown as SupabaseClient;
    const result = await deliverAdmissions(client);
    if (
      result.failed !== 2 || result.sent !== 5 ||
      accepted.join(",") !== "0,1,2,4,6" || sent.length !== 6
    ) throw Error("Unexpected queue confirmations");
    if (
      !sent[0].includes("private-code") ||
      !sent[0].includes("01/01/2027, 05:30 IST") ||
      !sent[1].includes("https://fixture.invalid/invite") || sent.some((t) =>
        t.includes("ref-3")
      )
    ) throw Error("Unexpected invitation content");
    if (
      linked[0] !== "invite:com.falimees.app://login-callback" ||
      linked[1] !== "recovery:com.falimees.app://login-callback"
    ) throw Error("Incorrect mobile activation link");
  } finally {
    globalThis.fetch = originalFetch;
    for (const [k, v] of Object.entries(old)) {
      if (v === undefined) Deno.env.delete(k);
      else Deno.env.set(k, v);
    }
  }
});

Deno.test("a missing mail provider does not consume offers or retries", async () => {
  const old = Deno.env.get("RESEND_API_KEY");
  try {
    Deno.env.delete("RESEND_API_KEY");
    const db = {
      rpc: () => {
        throw Error("Claimed mail before configuring delivery");
      },
    } as unknown as SupabaseClient;
    const result = await deliverAdmissions(db);
    if (result.delivery !== "not_configured") {
      throw Error("Missing configuration status");
    }
  } finally {
    if (old !== undefined) Deno.env.set("RESEND_API_KEY", old);
  }
});
