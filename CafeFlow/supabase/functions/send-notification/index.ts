// Supabase Edge Function scaffold. Provider secrets belong in Supabase secrets,
// never in browser JavaScript. Configure WHATSAPP_ACCESS_TOKEN / SMS provider
// credentials and approved templates before enabling external delivery.
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const auth = req.headers.get("Authorization");
  if (!auth) return new Response("Unauthorized", { status: 401 });
  const payload = await req.json().catch(() => null);
  if (!payload?.user_id || !payload?.title || !payload?.body) {
    return Response.json({ error: "user_id, title and body are required" }, { status: 400 });
  }
  // TODO: validate caller JWT and verify caller is authorized for the target user.
  // TODO: look up notification_preferences and verified phone number server-side.
  // TODO: send Web Push using VAPID; WhatsApp/SMS only with opt-in and provider setup.
  return Response.json({
    accepted: true,
    queued: [],
    message: "Notification event accepted. Configure a push and/or messaging provider to deliver externally."
  });
});
