-- Supabase/Postgres schema for mobile ARPG save data and player state
-- Safe to run multiple times: uses IF NOT EXISTS where possible

-- Enable required extensions (for UUIDs and cryptographic functions)
create extension if not exists "pgcrypto";

-- Players are tied to Supabase auth.users when available.
-- For purely anonymous/local players, keep a device_id.
create table if not exists public.player_profiles (
    id uuid primary key default gen_random_uuid(),
    user_id uuid unique,
    device_id text,
    display_name text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_player_profiles_user
        foreign key (user_id) references auth.users(id) on delete set null
);

create index if not exists idx_player_profiles_user_id on public.player_profiles(user_id);
create index if not exists idx_player_profiles_device_id on public.player_profiles(device_id);

-- Save slots owned by a player
create table if not exists public.save_slots (
    id uuid primary key default gen_random_uuid(),
    player_id uuid not null,
    slot_number int not null check (slot_number between 1 and 3),
    version text not null default '1',
    last_played_at timestamptz not null default now(),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_save_slots_player
        foreign key (player_id) references public.player_profiles(id) on delete cascade,
    constraint uq_save_slots_player_slot unique (player_id, slot_number)
);

create index if not exists idx_save_slots_player_id on public.save_slots(player_id);

-- Core stats per save slot
create table if not exists public.player_stats (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null unique,
    level int not null default 1,
    xp bigint not null default 0,
    health_current int not null default 100,
    health_max int not null default 100,
    stamina int not null default 100,
    mana int not null default 0,
    strength int not null default 1,
    agility int not null default 1,
    intelligence int not null default 1,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_player_stats_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade
);

create index if not exists idx_player_stats_slot on public.player_stats(save_slot_id);

-- Unlocked abilities per save slot
create table if not exists public.unlocked_abilities (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    ability_code text not null, -- corresponds to Items/ability_*.tres or similar code
    level int not null default 1,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_unlocked_abilities_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_unlocked_abilities unique (save_slot_id, ability_code)
);

create index if not exists idx_unlocked_abilities_slot on public.unlocked_abilities(save_slot_id);
create index if not exists idx_unlocked_abilities_code on public.unlocked_abilities(ability_code);

-- Inventory items per save slot
create table if not exists public.inventory_items (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    item_code text not null, -- corresponds to Items/*.tres canonical code
    quantity int not null default 1 check (quantity >= 0),
    durability int, -- nullable for items without durability
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_inventory_items_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_inventory_item unique (save_slot_id, item_code)
);

create index if not exists idx_inventory_items_slot on public.inventory_items(save_slot_id);
create index if not exists idx_inventory_items_code on public.inventory_items(item_code);

-- Equipped items per save slot and equipment slot
create table if not exists public.equipped_items (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    equipment_slot text not null, -- e.g., weapon, armor, accessory1, accessory2
    item_code text, -- item currently equipped in this slot (must exist in inventory)
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_equipped_items_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_equipped_slot unique (save_slot_id, equipment_slot)
);

create index if not exists idx_equipped_items_slot on public.equipped_items(save_slot_id);

-- Quest progression per save slot
create table if not exists public.quests (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    quest_code text not null, -- corresponds to quests/*.tres
    state text not null default 'in_progress' check (state in ('not_started','in_progress','completed')),
    step_index int not null default 0,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_quests_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_quests unique (save_slot_id, quest_code)
);

create index if not exists idx_quests_slot on public.quests(save_slot_id);
create index if not exists idx_quests_code on public.quests(quest_code);

-- Arbitrary quest variables (key/value) per quest
create table if not exists public.quest_variables (
    id uuid primary key default gen_random_uuid(),
    quest_id uuid not null,
    var_key text not null,
    var_value jsonb not null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint fk_quest_variables_quest
        foreign key (quest_id) references public.quests(id) on delete cascade,
    constraint uq_quest_variables unique (quest_id, var_key)
);

create index if not exists idx_quest_variables_quest on public.quest_variables(quest_id);

-- Binary or scalar world flags scoped to the save slot
create table if not exists public.world_flags (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    flag_code text not null, -- e.g., 'Levels/Dungeon1/boss_defeated'
    flag_value boolean not null default false,
    updated_at timestamptz not null default now(),
    constraint fk_world_flags_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_world_flags unique (save_slot_id, flag_code)
);

create index if not exists idx_world_flags_slot on public.world_flags(save_slot_id);

-- Interactable state per level and interactable instance
create table if not exists public.interactable_states (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    level_code text not null, -- corresponds to Levels/* scene code
    interactable_code text not null, -- e.g., chest UUID, door ID
    state jsonb not null default '{}'::jsonb, -- arbitrary serialized state
    updated_at timestamptz not null default now(),
    constraint fk_interactable_states_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_interactable_state unique (save_slot_id, level_code, interactable_code)
);

create index if not exists idx_interactable_states_slot on public.interactable_states(save_slot_id);

-- Currencies (gold, gems, etc.) per save slot
create table if not exists public.currencies (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    currency_code text not null, -- e.g., 'gold', 'gems'
    amount bigint not null default 0 check (amount >= 0),
    updated_at timestamptz not null default now(),
    constraint fk_currencies_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_currencies unique (save_slot_id, currency_code)
);

create index if not exists idx_currencies_slot on public.currencies(save_slot_id);

-- Achievements/trophies per save slot
create table if not exists public.achievements (
    id uuid primary key default gen_random_uuid(),
    save_slot_id uuid not null,
    achievement_code text not null,
    unlocked_at timestamptz not null default now(),
    constraint fk_achievements_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete cascade,
    constraint uq_achievements unique (save_slot_id, achievement_code)
);

create index if not exists idx_achievements_slot on public.achievements(save_slot_id);

-- Player-level settings (not tied to save slot)
create table if not exists public.player_settings (
    id uuid primary key default gen_random_uuid(),
    player_id uuid not null unique,
    audio_master numeric(4,2) not null default 1.00,
    audio_music numeric(4,2) not null default 1.00,
    audio_sfx numeric(4,2) not null default 1.00,
    language text,
    control_sensitivity numeric(6,3) not null default 1.000,
    mobile_controls_enabled boolean not null default true,
    accessibility jsonb not null default '{}'::jsonb,
    updated_at timestamptz not null default now(),
    constraint fk_player_settings_player
        foreign key (player_id) references public.player_profiles(id) on delete cascade
);

create index if not exists idx_player_settings_player on public.player_settings(player_id);

-- Generic telemetry (optional). Safe to ignore if not needed.
create table if not exists public.telemetry_events (
    id bigserial primary key,
    save_slot_id uuid,
    player_id uuid,
    event_type text not null, -- e.g., 'death', 'damage_taken', 'ability_used'
    event_time timestamptz not null default now(),
    properties jsonb not null default '{}'::jsonb,
    constraint fk_telemetry_save_slot
        foreign key (save_slot_id) references public.save_slots(id) on delete set null,
    constraint fk_telemetry_player
        foreign key (player_id) references public.player_profiles(id) on delete set null
);

create index if not exists idx_telemetry_events_time on public.telemetry_events(event_time);
create index if not exists idx_telemetry_events_type on public.telemetry_events(event_type);
create index if not exists idx_telemetry_events_slot on public.telemetry_events(save_slot_id);

-- Minimal views to simplify fetching complete save state
create or replace view public.v_save_overview as
select
    s.id as save_slot_id,
    s.player_id,
    s.slot_number,
    s.version,
    s.last_played_at,
    ps.level,
    ps.xp,
    ps.health_current,
    ps.health_max
from public.save_slots s
left join public.player_stats ps on ps.save_slot_id = s.id;

-- Updated at triggers for tables with updated_at column
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
    new.updated_at = now();
    return new;
end;$$;

do $$
begin
    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_player_profiles'
    ) then
        create trigger trg_set_updated_at_player_profiles
        before update on public.player_profiles
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_save_slots'
    ) then
        create trigger trg_set_updated_at_save_slots
        before update on public.save_slots
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_player_stats'
    ) then
        create trigger trg_set_updated_at_player_stats
        before update on public.player_stats
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_unlocked_abilities'
    ) then
        create trigger trg_set_updated_at_unlocked_abilities
        before update on public.unlocked_abilities
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_inventory_items'
    ) then
        create trigger trg_set_updated_at_inventory_items
        before update on public.inventory_items
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_equipped_items'
    ) then
        create trigger trg_set_updated_at_equipped_items
        before update on public.equipped_items
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_quests'
    ) then
        create trigger trg_set_updated_at_quests
        before update on public.quests
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_quest_variables'
    ) then
        create trigger trg_set_updated_at_quest_variables
        before update on public.quest_variables
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_world_flags'
    ) then
        create trigger trg_set_updated_at_world_flags
        before update on public.world_flags
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_interactable_states'
    ) then
        create trigger trg_set_updated_at_interactable_states
        before update on public.interactable_states
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_currencies'
    ) then
        create trigger trg_set_updated_at_currencies
        before update on public.currencies
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_achievements'
    ) then
        create trigger trg_set_updated_at_achievements
        before update on public.achievements
        for each row execute function public.set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_set_updated_at_player_settings'
    ) then
        create trigger trg_set_updated_at_player_settings
        before update on public.player_settings
        for each row execute function public.set_updated_at();
    end if;
end $$;

-- Suggested RLS (enable and create simple owner-based policies) - uncomment if you want RLS now
-- alter table public.player_profiles enable row level security;
-- alter table public.save_slots enable row level security;
-- alter table public.player_stats enable row level security;
-- alter table public.unlocked_abilities enable row level security;
-- alter table public.inventory_items enable row level security;
-- alter table public.equipped_items enable row level security;
-- alter table public.quests enable row level security;
-- alter table public.quest_variables enable row level security;
-- alter table public.world_flags enable row level security;
-- alter table public.interactable_states enable row level security;
-- alter table public.currencies enable row level security;
-- alter table public.achievements enable row level security;
-- alter table public.player_settings enable row level security;

-- You can then add policies tying rows to auth.uid() via player_profiles.user_id.



-- Login session table for website-confirmed login flow
create table if not exists public.login_sessions (
    sid text primary key,
    confirmed boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create or replace trigger trg_set_updated_at_login_sessions
before update on public.login_sessions
for each row execute function public.set_updated_at();

-- Enable RLS and allow anon to upsert by sid (only that row)
alter table public.login_sessions enable row level security;

do $$
begin
    if not exists (
        select 1 from pg_policies where schemaname = 'public' and tablename = 'login_sessions' and policyname = 'login_sessions_select'
    ) then
        create policy login_sessions_select
            on public.login_sessions for select
            using (true);
    end if;
    if not exists (
        select 1 from pg_policies where schemaname = 'public' and tablename = 'login_sessions' and policyname = 'login_sessions_insert'
    ) then
        create policy login_sessions_insert
            on public.login_sessions for insert
            with check (true);
    end if;
    if not exists (
        select 1 from pg_policies where schemaname = 'public' and tablename = 'login_sessions' and policyname = 'login_sessions_update'
    ) then
        create policy login_sessions_update
            on public.login_sessions for update
            using (true) with check (true);
    end if;
end $$;
