# TRVP online deployment pack

Independent private receipt record portal for mobile and desktop. Public users can look up an exact verification code and scan a QR code. Allowlisted administrators can manage taxpayer and receipt records and download/import a JSON backup.

The portal reports matches only from records its administrator entered. It is not affiliated with TRA, does not connect to TRA, and does not validate official EFD receipts. Do not use it to represent private entries as official receipts.

## Included

- `src/`: responsive frontend, public lookup, QR scanning, admin CRUD, and backup import/export.
- `supabase/schema.sql`: database structure, RLS policies, allowlist helper, and narrowly scoped public lookup RPC.
- `.env.example`: browser-safe Supabase project URL and publishable/anon key placeholders.
- `vercel.json`: SPA routing and basic response headers.

## Deploy with Supabase and Vercel

1. Create a Supabase project at [supabase.com](https://supabase.com/) and a Vercel account at [vercel.com](https://vercel.com/). Import this folder as a Vercel project using the Vite preset.
2. In Supabase **SQL Editor**, run all of `supabase/schema.sql`.
3. In Supabase **Authentication → Users**, create the administrator account with an email and a unique strong password. Disable public signups in **Authentication → Settings**. Add the deployed Vercel URL to Authentication's allowed redirect URLs (for example `https://your-project.vercel.app/**`).
4. Copy the new Auth user's UUID. In SQL Editor run `insert into public.admin_users(user_id) values ('UUID');` replacing `UUID` with that user's UUID. This is the admin allowlist. Do not give admin access to public users.
5. In Supabase **Project Settings → API** (or **API Keys**), copy the Project URL and the publishable/anon key. In Vercel **Project → Settings → Environment Variables**, add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` for Production and Preview. These two browser values are designed to be public; database RLS enforces access. Never place the `service_role` key in Vercel frontend variables or in this project.
6. Deploy from Vercel. For local preview, copy `.env.example` to `.env.local`, fill the two public values, then run `npm install`, `npm run dev`. For production build, run `npm run build`.
7. Open the deployed URL, use **Administrator** to sign in, add a taxpayer, then add receipt records. Verify with a code. QR scanning requires the production HTTPS URL and camera permission.
8. Use **Export backup** periodically. Store the downloaded JSON securely; it includes taxpayer contact details and receipt records. Import accepts only TRVP JSON backups and may encounter duplicate IDs/codes. Keep a separate backup before importing.

## Credentials and ownership

You need your own Supabase and Vercel accounts, an admin email/password entered directly in Supabase, and the Supabase project URL plus publishable/anon key entered in Vercel. Do not send passwords or secret keys in chat. A custom domain is optional and can be connected in Vercel after deployment.

## Security notes

- RLS allows table reads/writes only for user IDs explicitly listed in `admin_users`.
- The public RPC matches the entire entered code and returns only the public receipt display fields; it does not expose table-wide reads or taxpayer phone, email, or address.
- The Supabase service-role key bypasses RLS and is never needed by this frontend.
- Use a unique admin password, keep MFA enabled where available, and remove access by deleting the user's row from `admin_users` and disabling the Auth user.
- Backups are not encrypted by this app; protect them as sensitive records.
- The public form has no rate limiting or CAPTCHA. For a high-traffic deployment, add edge rate limiting/WAF rules and abuse monitoring before publishing broadly.

## Schema changes and backup restore

Manage records through the admin panel. For recovery, restore the JSON with **Import backup** after schema setup and admin allowlisting. For a blank-project full recovery, import taxpayers before receipts; the built-in importer follows that order. Existing IDs are upserted, while unique verification codes and taxpayer/receipt-number combinations remain enforced by Postgres.
