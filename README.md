# TECH SAMPRATHI 2K27 — Paper Presentation website

A responsive Vite + Supabase website built from the supplied NNRG assets and the official Paper Presentation guidelines. It includes the public event pages, original supplied Paytm QR image, team registration form, payment-proof upload, unique registration IDs, admin login/dashboard, manual payment status updates, private proof viewing and CSV export.

## Important status

This is a deployable project, **not a live deployed website yet**. No Vercel/Supabase account access or credentials were supplied. Until the owner connects Supabase and deploys this project, the registration form intentionally stays disabled and there is no valid public website URL to encode in the final registration QR. Do not distribute a QR for a placeholder URL.

The official PDF does not specify the actual symposium event dates or venue. Those are marked as awaiting organizer confirmation. The PDF says maximum two participants and ₹400 for two participants; this implementation configures two participant sections and charges ₹400/team. Confirm whether a single-participant team should be permitted before opening registration.

## Run locally

1. Install Node.js 20+.
2. In this folder run `npm install`.
3. Copy `.env.example` to `.env` and fill in the Supabase project URL and anon/public key.
4. Run `npm run dev`.

Never put a Supabase service-role key in `.env` variables prefixed with `VITE_` or in browser code.

## Configure Supabase

1. Create a Supabase project.
2. Open SQL Editor and run `supabase/schema.sql`.
3. In Authentication, create an administrator user (email/password). Disable public signups if only invited admins should log in.
4. Copy that user's UUID from Authentication → Users. In SQL Editor run:

   `insert into public.site_admins(user_id) values ('ADMIN-AUTH-USER-UUID');`

5. Add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to local `.env` and Vercel project environment variables.
6. Deploy the project to Vercel with framework preset Vite, build command `npm run build`, output directory `dist`.
7. Test a real registration, payment-proof upload, admin login, verify/reject, screenshot access, CSV export and refresh persistence before sharing the website QR.

## Deploy and create the final registration QR

After Vercel gives the real production URL (for example `https://your-project.vercel.app`), create the QR from that exact URL. The registration QR must not be confused with `public/assets/paytm-original-qr.jpg`, which is the payment QR supplied by the organizer. Test the registration QR with a phone before printing or distributing it.

## Data and security notes

- Registration rows are inserted through the `submit_paper_registration` database function and start as `Pending Verification`.
- Only UUIDs in `public.site_admins` can read/update/delete registrations or view private payment-proof files.
- The public form cannot mark a payment as verified.
- UTR values are unique to reduce duplicate submissions; a repeated UTR is rejected by the database.
- Payment proof storage is private; admin opens a short-lived signed URL.
- Keep the Supabase service-role key private. The browser uses only the anon/public key protected by RLS.

## Confirm before launch

- Event-day dates and venue (not in supplied PDF).
- Whether a one-person paper/team is allowed. The supplied guidelines state maximum two participants and fee ₹400 for two; they do not explicitly state the minimum.
- Confirm the coordinator roster and contact numbers transcribed from the supplied image.
