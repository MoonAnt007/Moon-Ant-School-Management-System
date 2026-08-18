# Moon Ant School Management System

A Flutter app (mobile + web) backed by a self-hosted Node.js/Express/Prisma API.

## Project layout

- `lib/` — Flutter app (Admin, Super Admin, Staff/Teacher, Parent).
- `backend/` — Express + Prisma + PostgreSQL API the app talks to.
- `supabase/` — legacy Supabase implementation, no longer used by the app.

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- [Node.js](https://nodejs.org/) 18+
- A PostgreSQL database (local install, or a container: `docker run -d -p 5432:5432 -e POSTGRES_PASSWORD=postgres postgres`)

## 1. Backend setup

```bash
cd backend
npm install
cp .env.example .env   # then edit DATABASE_URL / JWT_SECRET for your own Postgres
npx prisma migrate deploy
npm run seed            # creates demo school + admin/teacher/parent/super-admin accounts
npm run dev              # starts the API on http://localhost:4000
```

Demo login credentials created by `npm run seed` (password `MoonAnt@2026` for all):

| Role        | Phone        |
| ----------- | ------------ |
| Super Admin | 9000000009   |
| Admin       | 9000000001   |
| Teacher     | 9000000002   |
| Parent      | 9000000003   |

## 2. Flutter app setup

```bash
cp api_env.example.json api_env.json   # points the app at your backend
flutter pub get
flutter run -d chrome --dart-define-from-file=api_env.json
```

Edit `api_env.json`'s `API_BASE_URL` if your backend isn't on `http://localhost:4000` (e.g. a physical device needs your machine's LAN IP, not `localhost`).

## Notes

- `backend/.env` and `api_env.json` are both gitignored (they're per-environment secrets/config) — always copy from the matching `.example` file.
- The Super Admin role logs in with the same screen as everyone else; the "School Name" field can be left as-is or blank, since a Super Admin isn't tied to a school.
