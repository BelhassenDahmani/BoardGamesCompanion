# Bringing a backup back

`community.sql` holds the accounts (with their encrypted passwords), profiles, friends,
communities, shared games and plays, tables, votes and guides. The files of the photos are not in
it, only what is known about them.

1. Take `community.sql` from the private backup repository. Its history has every week.
2. Have a new, empty Supabase project and run `supabase/schema.sql` in its SQL editor.
3. Load the backup, with the "Session pooler" address of the new project:

   ```sh
   psql "$SUPABASE_DB_URL" --single-transaction -v ON_ERROR_STOP=1 \
     -c 'set session_replication_role = replica' -f community.sql
   ```

4. Put the address and the publishable key of the new project in
   `board_games_companion/lib/services/community_client.dart` and build the app again.

Everybody signs in with the same email and password as before.

This is tried on every change by `.github/workflows/community-server.yml`.
