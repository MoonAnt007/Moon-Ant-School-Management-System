// Creates a real login account (auth user + profile + linkage rows) for a
// teacher, parent, or admin. Callable only by an already-authenticated admin.
//
// This exists because `profiles` has NO client-side INSERT policy at all
// (see supabase/schema.sql) — accounts can only be created here, using the
// service-role key, which never ships in the Flutter app. Deploy with:
//   npx supabase login
//   npx supabase link --project-ref <your-project-ref>
//   npx supabase functions deploy admin-provision-account

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

function normalizePhone(phone: string): string {
  return phone.replace(/\D/g, '').slice(-10);
}

type ProvisionRequest = {
  role: 'teacher' | 'parent' | 'admin';
  name: string;
  phone: string;
  password: string;
  designation?: string;
  contact_email?: string;
  subject_id?: string;
  class_subject_assignments?: { class_id: string; subject_id: string }[];
  guardian_links?: { student_id: string; relationship: string; is_primary?: boolean }[];
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS_HEADERS });
  if (req.method !== 'POST') return json({ error: 'method not allowed' }, 405);

  const authHeader = req.headers.get('Authorization');
  if (!authHeader) return json({ error: 'missing Authorization header' }, 401);

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

  // Verify the caller's identity using their own JWT — never trust a
  // client-supplied user id.
  const callerClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: callerAuth, error: callerAuthError } = await callerClient.auth.getUser();
  if (callerAuthError || !callerAuth.user) return json({ error: 'invalid session' }, 401);

  // Service-role client bypasses RLS — used for every privileged step below.
  const admin = createClient(supabaseUrl, serviceRoleKey);

  const { data: callerProfile, error: callerProfileError } = await admin
    .from('profiles')
    .select('role, school_id')
    .eq('id', callerAuth.user.id)
    .single();
  if (callerProfileError || !callerProfile || callerProfile.role !== 'admin') {
    return json({ error: 'caller is not an admin' }, 403);
  }
  const schoolId = callerProfile.school_id as string;

  let body: ProvisionRequest;
  try {
    body = await req.json();
  } catch {
    return json({ error: 'invalid JSON body' }, 400);
  }

  if (!body.role || !body.name?.trim() || !body.phone?.trim() || !body.password) {
    return json({ error: 'role, name, phone and password are required' }, 400);
  }
  if (!['teacher', 'parent', 'admin'].includes(body.role)) {
    return json({ error: 'invalid role' }, 400);
  }
  if (body.role === 'parent' && (!body.guardian_links || body.guardian_links.length === 0)) {
    return json({ error: 'parent accounts require at least one guardian_links entry' }, 400);
  }

  const { data: school, error: schoolError } = await admin.from('schools').select('slug').eq('id', schoolId).single();
  if (schoolError || !school) return json({ error: 'school not found' }, 500);

  const phoneDigits = normalizePhone(body.phone);
  if (phoneDigits.length !== 10) return json({ error: 'phone must contain 10 digits' }, 400);

  const existingPhone = await admin
    .from('profiles')
    .select('id')
    .eq('school_id', schoolId)
    .eq('phone', phoneDigits)
    .maybeSingle();
  if (existingPhone.data) return json({ error: 'phone already registered in this school' }, 409);

  const authEmail = `u${phoneDigits}@${school.slug}.accounts.internal`;

  const { data: created, error: createError } = await admin.auth.admin.createUser({
    email: authEmail,
    password: body.password,
    email_confirm: true,
    user_metadata: { name: body.name.trim(), role: body.role },
  });
  if (createError || !created.user) {
    return json({ error: `failed to create auth user: ${createError?.message ?? 'unknown error'}` }, 500);
  }
  const newUserId = created.user.id;

  // From here on, roll back the auth user on any failure so we never leave
  // an orphaned auth.users row with no matching profile.
  try {
    const { error: profileError } = await admin.from('profiles').insert({
      id: newUserId,
      school_id: schoolId,
      role: body.role,
      name: body.name.trim(),
      phone: phoneDigits,
      auth_email: authEmail,
      contact_email: body.contact_email?.trim() || null,
      designation: body.designation?.trim() || null,
      subject_id: body.subject_id || null,
    });
    if (profileError) throw new Error(`profile insert failed: ${profileError.message}`);

    if (body.role === 'teacher' && body.class_subject_assignments?.length) {
      const { error: tcsError } = await admin.from('teacher_class_subjects').insert(
        body.class_subject_assignments.map((a) => ({
          teacher_id: newUserId,
          class_id: a.class_id,
          subject_id: a.subject_id,
        })),
      );
      if (tcsError) throw new Error(`teacher_class_subjects insert failed: ${tcsError.message}`);
    }

    if (body.role === 'parent' && body.guardian_links?.length) {
      const { error: guardianError } = await admin.from('student_guardians').insert(
        body.guardian_links.map((g) => ({
          student_id: g.student_id,
          guardian_id: newUserId,
          relationship: g.relationship,
          is_primary: g.is_primary ?? false,
        })),
      );
      if (guardianError) throw new Error(`student_guardians insert failed: ${guardianError.message}`);
    }

    return json({ profile_id: newUserId, auth_user_id: newUserId, auth_email: authEmail });
  } catch (err) {
    await admin.auth.admin.deleteUser(newUserId);
    return json({ error: err instanceof Error ? err.message : 'unknown error' }, 500);
  }
});
