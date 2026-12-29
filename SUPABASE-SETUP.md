# HZA Arcade backend setup

This repository is a static GitHub Pages site. Shared accounts and cross-device rankings need a hosted database/auth service. The site integration is prepared for Supabase, but it will stay in setup mode until the project URL and publishable key are configured.

## 1. Create a Supabase project
Create a project in Supabase. In Authentication settings, enable Email signups. Keep email confirmation enabled if you want email verification.

## 2. Create the database
Open **SQL Editor** in the Supabase dashboard, paste the full contents of `supabase-setup.sql`, and run it.

The SQL creates:
- Public player profiles with unique pseudonymous usernames.
- A server-side XP award function with basic per-user rate limits.
- A public global XP leaderboard.
- Row Level Security policies; browser clients cannot directly insert XP events.

## 3. Configure the website
In `index.html`, find the `HZA_SUPABASE_CONFIG` object near the end of the main script and replace:
- `https://YOUR_PROJECT_ID.supabase.co` with your project's Project URL.
- `YOUR_SUPABASE_PUBLISHABLE_KEY` with the project's **publishable** key (or legacy anon key).

Never put a Supabase secret/service-role key in website code or send it in chat. The publishable key is designed for browser use when RLS is correctly configured.

## 4. Test
Deploy the GitHub Pages update, open the site, create an account with an email you control and a pseudonymous username (3–16 letters, numbers, underscores), verify your email if prompted, then sign in. XP and game-launch totals will sync across devices when you sign in.

## Important limitations
- The current global ranking is based on arcade XP/game launches, not verified per-game high scores.
- Basic server-side rate limits deter casual spam but do not make client-played games cheat-proof.
- Do not use your real name as your public username. The leaderboard displays usernames, XP and game counts only.
- Keep your email private; it is used by Supabase Auth and is not displayed on the leaderboard.
