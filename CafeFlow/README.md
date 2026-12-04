# CafeFlow V1

A responsive, bilingual (English/Arabic) cafe operations application starter.

## Included
- Supabase email/password authentication
- Owner / supervisor / employee roles
- Responsive premium espresso-and-ivory UI
- Dashboard, tasks, orders, inventory, suppliers, employees, AI assistant and settings views
- Manual task assignment and a basic workload-aware automatic assignment helper
- Task/order/inventory/supplier CRUD through Supabase
- Notification preferences, in-app notification history and browser sound alerts
- Supabase SQL schema with Row Level Security
- Supabase Edge Function scaffold for server-side notification delivery
- Web Push / WhatsApp / SMS integration points documented

## Important
This is a V1 codebase starter, not a finished production release or live-connected business system yet. You must create your own Supabase project, run `database/schema.sql`, configure values in `js/config.js`, and deploy/configure the Edge Function integrations. WhatsApp/SMS and Web Push require provider credentials and device/browser permissions. Do not put provider secrets in frontend files.

## Run locally
Because this is a static site, you can open `index.html` for the demo shell. For authentication and database features, serve the folder over HTTP (for example with VS Code Live Server) and configure Supabase.

No Node/npm build step is required. Do not open the page directly as `file://`; browser modules and service workers need an HTTP/HTTPS origin. On a computer with Python 3, run `python3 -m http.server 8000` inside this folder and visit `http://localhost:8000`.

## Setup
1. Create a Supabase project.
2. Open SQL Editor and run `database/schema.sql`.
3. Copy `js/config.example.js` to `js/config.js`.
4. Add your Supabase project URL and anon key to `js/config.js`.
5. Deploy the folder to Cloudflare Pages (direct upload or GitHub integration).
6. Create the first account using Sign Up. The first user must be promoted to owner by running the SQL snippet below in Supabase SQL Editor:

```sql
update public.profiles set role = 'owner' where email = 'YOUR_EMAIL';
```

7. Invite the remaining five users from Supabase Auth, then create their profiles / assign branch and role through the app or SQL.

## Notifications
- In-app notifications and sound work while CafeFlow is open (sound may require an initial user interaction).
- Browser push requires HTTPS, a service worker, VAPID keys and a server-side sender. A scaffold is included in `supabase/functions/send-notification/`.
- WhatsApp Business Platform and SMS require a verified sender/provider account. Use the Edge Function scaffold; never expose access tokens in browser code.
- Phone numbers are stored in E.164 format (example: +9715XXXXXXXX). Verify consent before messaging employees.

## Security checklist before real business use
- Set a strong Supabase Auth password policy and enable email confirmation.
- Review RLS policies with separate owner and employee test accounts.
- Configure backups and database retention.
- Add a verified WhatsApp/SMS provider and approved templates if needed.
- Configure Web Push VAPID keys and test on the actual phones.
- Do not store customer payment card data; keep payments in the existing POS.
- POS integration is intentionally postponed until the POS vendor/API is identified.

## First business setup
After creating your first Auth user, run a one-time setup in SQL Editor (replace values):

```sql
with b as (insert into public.businesses(name) values ('Your Cafe Name') returning id),
br as (insert into public.branches(business_id,name) select id,'Main Branch' from b returning id,business_id)
update public.profiles p set business_id=br.business_id,branch_id=br.id,role='owner',full_name='Owner'
from br where p.email='YOUR_EMAIL';
```

For each additional employee, invite them through Supabase Authentication, then assign their profile to the same business/branch and set role to `employee` (or `supervisor` for a trusted manager). Only owners/supervisors should manage roles.
