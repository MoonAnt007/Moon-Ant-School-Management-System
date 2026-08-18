-- Fixes: "infinite recursion detected in policy for relation chat_participants" (42P17)
-- Run this once in the Supabase SQL Editor on your existing project.

create or replace function is_chat_participant(p_thread_id uuid) returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from chat_participants where thread_id = p_thread_id and profile_id = auth.uid()
  );
$$;
grant execute on function is_chat_participant(uuid) to authenticated;

drop policy if exists chat_threads_select on chat_threads;
drop policy if exists chat_participants_select on chat_participants;
drop policy if exists chat_messages_select on chat_messages;
drop policy if exists chat_messages_insert on chat_messages;

create policy chat_threads_select on chat_threads for select using (is_chat_participant(id));
create policy chat_participants_select on chat_participants for select using (is_chat_participant(thread_id));
create policy chat_messages_select on chat_messages for select using (is_chat_participant(chat_messages.thread_id));
create policy chat_messages_insert on chat_messages for insert with check (
  sender_id = auth.uid() and is_chat_participant(chat_messages.thread_id)
);
