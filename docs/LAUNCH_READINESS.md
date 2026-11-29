# MAVORA launch readiness

Last reviewed: 2026-11-29

## Current verified state

- GitHub Pages deployment pipeline validates frontend JavaScript, the service worker, PWA manifest, and required public assets before publishing.
- Supabase production project: `mavora-production`.
- 17 public application tables have Row Level Security enabled.
- Tenant access helpers are in the non-exposed `private` schema. No public-schema SECURITY DEFINER function was found executable by `anon` or `authenticated` during the latest privilege audit.
- Store ownership and membership writes are restricted; support-ticket state is backend-managed.
- Product creation, stock adjustments, order creation, and order status changes use transactional server-side RPC implementations.
- Four Edge Functions are active: `store-assistant`, `create-paddle-checkout`, `paddle-webhook`, and `create-support-ticket`.
- Paddle webhook signature verification uses the raw request body, HMAC-SHA256, a five-second timestamp tolerance, duplicate-event handling, and an atomic event claim.
- AI catalog context and provider request duration are bounded; failed provider requests refund the reserved monthly reply quota.
- Cloud dashboard includes email/password, magic-link, optional Google OAuth, and optional TOTP authenticator enrollment.
- Cloud dashboard uses a restrictive Content Security Policy and a pinned Supabase browser SDK.
- Health advisor returned no lints at the last review.

## Not approved for commercial production

Do not mark the service live or enable paid plans until all items below are complete.

### Authentication

- Enable Supabase leaked-password protection in Authentication settings. Current security advisor still reports it disabled.
- Select the strongest supported password requirements in Supabase Auth settings.
- Verify the email confirmation, password recovery, magic-link redirect allowlist, and TOTP enrollment/challenge flows with real test accounts.
- Configure Google OAuth credentials and callback URLs before advertising Google sign-in.
- Phone sign-in is not enabled; an SMS provider and cost review are required before adding it.

### Payments

- Obtain Paddle seller approval and complete account/business verification.
- Configure Paddle sandbox API key, notification destination secret, and six recurring price IDs.
- Simulate successful, failed, cancelled, renewed, and out-of-order subscription events in Paddle Sandbox.
- Verify refunds, cancellations, customer portal behavior, tax handling, and invoice emails.
- Keep every plan's `is_sellable` value false until all tests pass.
- Do not switch `PADDLE_ENVIRONMENT` to production before Paddle approves the seller account and production tests are signed off.

### AI

- Confirm `OPENAI_API_KEY` is set as a Supabase Edge Function secret without exposing it in GitHub or the browser.
- Test a signed-in user with an active subscription, quota exhaustion, provider failure, and cross-store access denial.
- Review actual per-response token usage and plan margins before selling quotas.

### Backups and operations

- Configure encrypted backup secrets in GitHub Actions.
- Run a backup and perform a restore into a separate test project; a successful backup upload alone is not a restore test.
- Configure monitoring and alerts for Edge Function errors, webhook failures, database capacity, and backup failures.
- Create a support operator workflow for ticket replies and escalation.
- Add team invitations through a trusted server-side flow before enabling staff management.

### Legal and brand

- Confirm MAVORA name and trademark availability before public launch.
- Publish final terms, privacy notice, data-processing terms, contact details, and refund policy after legal review.
- Review Moroccan Law 09-08 / CNDP requirements and international data transfers with qualified counsel.
- Configure a branded domain and verify DNS, TLS, redirects, and allowed authentication redirect URLs.

### Acceptance tests

- Test two independent stores with separate users and prove that neither can read or mutate the other's data.
- Test product creation, stock decrement, insufficient stock, concurrent orders, cancellation, return, and duplicate status changes.
- Test backup restoration and export/import.
- Test the PWA on Android Chrome and iOS Safari, including install, login, recovery, offline shell, and session expiry.
- Complete a security review and independent penetration test before handling real customer data.

## Secret handling

Never commit `service_role`, database passwords, OpenAI keys, Paddle API keys, webhook secrets, backup credentials, or age private keys. The browser publishable key is public by design; it does not replace Row Level Security.
