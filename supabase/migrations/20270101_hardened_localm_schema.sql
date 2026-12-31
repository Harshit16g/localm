-- ============================================================================
-- LocaLLM Hardened Idempotent Schema Migration (2027-01-01)
-- Consolidates profiles extensions, AI module tables, collaborative rooms,
-- strict RLS (TO authenticated + initplan (select auth.uid()) + WITH CHECK),
-- CVE-2018-1058 search_path hardening, Realtime publication, and Storage limits.
-- Safe to re-run multiple times (idempotent).
-- ============================================================================

-- 1. Extend public.profiles for AI agent accounts
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_agent BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS agent_metadata JSONB;

-- 2. Harden handle_new_user() trigger function (search_path + idempotent insert)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, created_at, theme_preference)
  VALUES (
    NEW.id,
    NEW.email,
    NEW.raw_user_meta_data->>'full_name',
    NOW(),
    'system'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

-- 3. Collaborative Rooms, Members, Messages & Public Posts
CREATE TABLE IF NOT EXISTS public.rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT,
  description TEXT,
  type TEXT CHECK (type IN ('private', 'ai', 'thread')) NOT NULL,
  status TEXT CHECK (status IN ('open', 'concluded')) NOT NULL DEFAULT 'open',
  is_public BOOLEAN NOT NULL DEFAULT false,
  owner_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.room_members (
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
  profile_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role TEXT CHECK (role IN ('owner', 'member', 'ai')) NOT NULL DEFAULT 'member',
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (room_id, profile_id)
);

CREATE TABLE IF NOT EXISTS public.room_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
  sender_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  content TEXT NOT NULL,
  is_proposal BOOLEAN NOT NULL DEFAULT false,
  proposal_status TEXT CHECK (proposal_status IN ('pending', 'approved', 'rejected')),
  approved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID REFERENCES public.rooms(id) ON DELETE SET NULL,
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  content TEXT NOT NULL,
  metadata JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. AI Module Tables (user-owned tables default user_id to auth.uid())
CREATE TABLE IF NOT EXISTS public.localbook_transactions (
  id SERIAL PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  amount NUMERIC NOT NULL,
  type TEXT CHECK (type IN ('income', 'expense')) NOT NULL,
  category TEXT NOT NULL,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE TABLE IF NOT EXISTS public.krishibot_advice (
  id SERIAL PRIMARY KEY,
  crop_name TEXT NOT NULL,
  topic TEXT NOT NULL,
  content TEXT NOT NULL,
  recommended_season TEXT
);

CREATE TABLE IF NOT EXISTS public.medguide_conditions (
  id SERIAL PRIMARY KEY,
  symptoms TEXT NOT NULL,
  title TEXT NOT NULL,
  first_aid TEXT NOT NULL,
  description TEXT
);

CREATE TABLE IF NOT EXISTS public.tutorbot_qa (
  id SERIAL PRIMARY KEY,
  subject TEXT NOT NULL,
  topic TEXT NOT NULL,
  question TEXT NOT NULL,
  answer TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS public.salesbuddy_inventory (
  id SERIAL PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  item_name TEXT NOT NULL,
  stock_quantity INT NOT NULL DEFAULT 0,
  price_per_unit NUMERIC NOT NULL DEFAULT 0,
  UNIQUE (user_id, item_name)
);

CREATE TABLE IF NOT EXISTS public.salesbuddy_sales (
  id SERIAL PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  item_name TEXT NOT NULL,
  quantity_sold INT NOT NULL,
  total_amount NUMERIC NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- 5. Performance Indexes (foreign keys & common query filters)
CREATE INDEX IF NOT EXISTS idx_rooms_owner_id ON public.rooms(owner_id);
CREATE INDEX IF NOT EXISTS idx_rooms_is_public ON public.rooms(is_public) WHERE is_public = true;
CREATE INDEX IF NOT EXISTS idx_room_members_profile_id ON public.room_members(profile_id);
CREATE INDEX IF NOT EXISTS idx_room_messages_room_created ON public.room_messages(room_id, created_at ASC);
CREATE INDEX IF NOT EXISTS idx_room_messages_sender_id ON public.room_messages(sender_id);
CREATE INDEX IF NOT EXISTS idx_posts_room_id ON public.posts(room_id);
CREATE INDEX IF NOT EXISTS idx_posts_author_created ON public.posts(author_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_localbook_user_created ON public.localbook_transactions(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_salesbuddy_inventory_user ON public.salesbuddy_inventory(user_id);
CREATE INDEX IF NOT EXISTS idx_salesbuddy_sales_user_created ON public.salesbuddy_sales(user_id, created_at DESC);

-- 6. SECURITY DEFINER RLS helper functions (break recursion safely)
CREATE OR REPLACE FUNCTION public.get_my_room_ids()
RETURNS SETOF UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT room_id FROM public.room_members WHERE profile_id = (SELECT auth.uid());
$$;

CREATE OR REPLACE FUNCTION public.is_room_member(p_room_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.room_members
    WHERE room_id = p_room_id AND profile_id = (SELECT auth.uid())
  );
$$;

CREATE OR REPLACE FUNCTION public.is_room_owner(p_room_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.rooms
    WHERE id = p_room_id AND owner_id = (SELECT auth.uid())
  );
$$;

REVOKE EXECUTE ON FUNCTION public.get_my_room_ids() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.is_room_member(UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.is_room_owner(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_room_ids() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_room_member(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_room_owner(UUID) TO authenticated;

-- 7. Explicit Data API Grants
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON public.app_config, public.krishibot_advice, public.medguide_conditions, public.tutorbot_qa, public.posts TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rooms, public.room_members, public.room_messages, public.posts TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.localbook_transactions, public.salesbuddy_inventory, public.salesbuddy_sales TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- 8. Enable RLS on all exposed tables
ALTER TABLE public.app_config              ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles                ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rooms                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_members            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_messages           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.posts                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.localbook_transactions  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.krishibot_advice        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.medguide_conditions     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tutorbot_qa             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.salesbuddy_inventory    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.salesbuddy_sales        ENABLE ROW LEVEL SECURITY;

-- 9. Reset policies cleanly (preserve app_config public read policy)
DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN (
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename IN (
        'profiles', 'rooms', 'room_members', 'room_messages', 'posts',
        'localbook_transactions', 'krishibot_advice', 'medguide_conditions',
        'tutorbot_qa', 'salesbuddy_inventory', 'salesbuddy_sales'
      )
  ) LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I', r.policyname, r.schemaname, r.tablename);
  END LOOP;
END $$;

-- Profiles: authenticated users can view profiles (needed for search & room chats)
CREATE POLICY "profiles_select_authenticated"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "profiles_insert_own"
  ON public.profiles FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = id);

CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) = id)
  WITH CHECK ((SELECT auth.uid()) = id);

-- Rooms
CREATE POLICY "rooms_select"
  ON public.rooms FOR SELECT
  TO authenticated
  USING (
    is_public = true
    OR owner_id = (SELECT auth.uid())
    OR id IN (SELECT public.get_my_room_ids())
  );

CREATE POLICY "rooms_insert_own"
  ON public.rooms FOR INSERT
  TO authenticated
  WITH CHECK (owner_id = (SELECT auth.uid()));

CREATE POLICY "rooms_update_owner"
  ON public.rooms FOR UPDATE
  TO authenticated
  USING (owner_id = (SELECT auth.uid()))
  WITH CHECK (owner_id = (SELECT auth.uid()));

CREATE POLICY "rooms_delete_owner"
  ON public.rooms FOR DELETE
  TO authenticated
  USING (owner_id = (SELECT auth.uid()));

-- Room Members
CREATE POLICY "room_members_select_own"
  ON public.room_members FOR SELECT
  TO authenticated
  USING (profile_id = (SELECT auth.uid()));

CREATE POLICY "room_members_select_peers"
  ON public.room_members FOR SELECT
  TO authenticated
  USING (room_id IN (SELECT public.get_my_room_ids()));

CREATE POLICY "room_members_insert"
  ON public.room_members FOR INSERT
  TO authenticated
  WITH CHECK (
    profile_id = (SELECT auth.uid())
    OR public.is_room_owner(room_id)
  );

CREATE POLICY "room_members_update_owner"
  ON public.room_members FOR UPDATE
  TO authenticated
  USING (public.is_room_owner(room_id))
  WITH CHECK (public.is_room_owner(room_id));

CREATE POLICY "room_members_delete"
  ON public.room_members FOR DELETE
  TO authenticated
  USING (
    profile_id = (SELECT auth.uid())
    OR public.is_room_owner(room_id)
  );

-- Room Messages
CREATE POLICY "room_messages_select"
  ON public.room_messages FOR SELECT
  TO authenticated
  USING (public.is_room_member(room_id));

CREATE POLICY "room_messages_insert"
  ON public.room_messages FOR INSERT
  TO authenticated
  WITH CHECK (
    sender_id = (SELECT auth.uid())
    AND public.is_room_member(room_id)
  );

CREATE POLICY "room_messages_update"
  ON public.room_messages FOR UPDATE
  TO authenticated
  USING (
    sender_id = (SELECT auth.uid())
    OR public.is_room_owner(room_id)
  )
  WITH CHECK (
    sender_id = (SELECT auth.uid())
    OR public.is_room_owner(room_id)
  );

CREATE POLICY "room_messages_delete"
  ON public.room_messages FOR DELETE
  TO authenticated
  USING (
    sender_id = (SELECT auth.uid())
    OR public.is_room_owner(room_id)
  );

-- Posts (public readable feed, authenticated writes by author or room member)
CREATE POLICY "posts_select_public"
  ON public.posts FOR SELECT
  TO anon, authenticated
  USING (true);

CREATE POLICY "posts_insert"
  ON public.posts FOR INSERT
  TO authenticated
  WITH CHECK (
    author_id = (SELECT auth.uid())
    OR (room_id IS NOT NULL AND public.is_room_member(room_id))
  );

CREATE POLICY "posts_update_author"
  ON public.posts FOR UPDATE
  TO authenticated
  USING (author_id = (SELECT auth.uid()))
  WITH CHECK (author_id = (SELECT auth.uid()));

CREATE POLICY "posts_delete_author"
  ON public.posts FOR DELETE
  TO authenticated
  USING (author_id = (SELECT auth.uid()));

-- User-isolated LocalBook & SalesBuddy tables (NO anon exposure of user records)
CREATE POLICY "localbook_select_own"
  ON public.localbook_transactions FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY "localbook_insert_own"
  ON public.localbook_transactions FOR INSERT
  TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "localbook_update_own"
  ON public.localbook_transactions FOR UPDATE
  TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "localbook_delete_own"
  ON public.localbook_transactions FOR DELETE
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY "inventory_select_own"
  ON public.salesbuddy_inventory FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY "inventory_insert_own"
  ON public.salesbuddy_inventory FOR INSERT
  TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "inventory_update_own"
  ON public.salesbuddy_inventory FOR UPDATE
  TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "inventory_delete_own"
  ON public.salesbuddy_inventory FOR DELETE
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY "sales_select_own"
  ON public.salesbuddy_sales FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY "sales_insert_own"
  ON public.salesbuddy_sales FOR INSERT
  TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "sales_update_own"
  ON public.salesbuddy_sales FOR UPDATE
  TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "sales_delete_own"
  ON public.salesbuddy_sales FOR DELETE
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

-- Read-only reference tables (accessible in both Guest & Authenticated modes)
CREATE POLICY "krishibot_select_public"
  ON public.krishibot_advice FOR SELECT
  TO anon, authenticated
  USING (true);

CREATE POLICY "medguide_select_public"
  ON public.medguide_conditions FOR SELECT
  TO anon, authenticated
  USING (true);

CREATE POLICY "tutorbot_select_public"
  ON public.tutorbot_qa FOR SELECT
  TO anon, authenticated
  USING (true);

-- 10. Harden avatars Storage bucket & policies (5 MB, image MIME allowlist, TO authenticated)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('avatars', 'avatars', true, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN (
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
  ) LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON storage.objects', r.policyname);
  END LOOP;
END $$;

CREATE POLICY "avatars_public_read"
  ON storage.objects FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'avatars');

CREATE POLICY "avatars_owner_insert"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

CREATE POLICY "avatars_owner_update"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  )
  WITH CHECK (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

CREATE POLICY "avatars_owner_delete"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

-- 11. Enable Supabase Realtime for live room chat streaming
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'room_messages'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.room_messages;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rooms'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rooms;
  END IF;
END $$;

-- 12. Seed AI assistant user & profile (idempotent)
INSERT INTO auth.users (id, email, raw_user_meta_data, created_at, updated_at)
VALUES (
  '00000000-0000-0000-0000-000000000000',
  'ai_assistant@locallm.app',
  '{"full_name": "LocaLLM AI"}'::jsonb,
  NOW(),
  NOW()
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, email, full_name, is_agent)
VALUES (
  '00000000-0000-0000-0000-000000000000',
  'ai_assistant@locallm.app',
  'LocaLLM AI',
  true
)
ON CONFLICT (id) DO UPDATE SET
  is_agent = true,
  full_name = EXCLUDED.full_name;

-- 13. Seed reference knowledge tables idempotently
INSERT INTO public.krishibot_advice (crop_name, topic, content, recommended_season)
SELECT v.crop_name, v.topic, v.content, v.recommended_season
FROM (VALUES
  ('wheat', 'fertilizer', 'Apply Urea (120kg/ha) and Single Super Phosphate (SSP) (50kg/ha). First application at sowing, second at crown root initiation (21 days).', 'rabi'),
  ('wheat', 'pest', 'For Leaf Rust or Stripe Rust, spray Propiconazole 25 EC @ 0.1% or Tebuconazole 250 EC @ 0.05% immediately upon seeing symptoms.', 'rabi'),
  ('wheat', 'irrigation', 'Wheat requires 5-6 critical irrigations: Crown Root Initiation (21 DAS), Tillering (40 DAS), Late Jointing (60 DAS), Flowering (80 DAS), Milking (100 DAS).', 'rabi'),
  ('rice', 'soil', 'Requires clay or clayey-loam soils which retain water well. Optimum soil pH is 5.5 to 6.5.', 'kharif'),
  ('rice', 'pest', 'For Stem Borer, use Cartap Hydrochloride 4G @ 25 kg/ha or spray Chlorantraniliprole 18.5 SC @ 150 ml/ha.', 'kharif'),
  ('maize', 'fertilizer', 'Apply Nitrogen, Phosphorus, and Potassium in 120:60:40 ratio. Apply full P & K at planting, Nitrogen in three equal splits.', 'kharif'),
  ('cotton', 'pest', 'For Pink Bollworm, install pheromone traps @ 5 per hectare and spray Neem oil (1% EC) or Emamectin Benzoate 5 SG @ 250 g/ha.', 'kharif')
) AS v(crop_name, topic, content, recommended_season)
WHERE NOT EXISTS (
  SELECT 1 FROM public.krishibot_advice k
  WHERE k.crop_name = v.crop_name AND k.topic = v.topic
);

INSERT INTO public.medguide_conditions (symptoms, title, first_aid, description)
SELECT v.symptoms, v.title, v.first_aid, v.description
FROM (VALUES
  ('burn, heat, red skin', 'Minor Heat Burns', '1. Cool the burn with cool running water for 10-20 minutes. Do NOT use ice. 2. Remove tight jewelry/clothing before swelling begins. 3. Cover with a sterile non-stick bandage. 4. Do NOT break blisters.', 'First and second-degree burns affecting outer skin layers.'),
  ('cut, bleeding, wound', 'Cuts and Minor Wounds', '1. Rinse gently with clean water. 2. Apply direct pressure with a clean cloth or sterile dressing. 3. Elevate the injured area if possible. 4. Apply antibacterial ointment and cover with a sterile bandage.', 'Surface breaks in skin causing light to moderate bleeding.'),
  ('fracture, bone break, swelling', 'Sprains and Fractures', '1. Keep injured limb still and supported. Do NOT realign a bone. 2. Apply R.I.C.E: Rest, Ice (wrapped), Compression, Elevation. 3. Seek professional medical attention immediately.', 'Ligament injuries or bone breaks with pain, swelling, and limited movement.'),
  ('dehydration, dizziness, heat stroke', 'Heat Exhaustion and Dehydration', '1. Move person to cool shaded area. 2. Lie down and elevate legs slightly. 3. Loosen tight clothing. 4. Sip cool water or ORS. Avoid caffeine or alcohol.', 'Excessive heat exposure and fluid loss causing dizziness, cramps, or heavy sweating.')
) AS v(symptoms, title, first_aid, description)
WHERE NOT EXISTS (
  SELECT 1 FROM public.medguide_conditions m WHERE m.title = v.title
);

INSERT INTO public.tutorbot_qa (subject, topic, question, answer)
SELECT v.subject, v.topic, v.question, v.answer
FROM (VALUES
  ('science', 'photosynthesis', 'What is photosynthesis?', 'Photosynthesis converts light energy into chemical energy (glucose): 6CO2 + 6H2O + light -> C6H12O6 + 6O2. It takes place inside chloroplasts containing chlorophyll.'),
  ('science', 'water cycle', 'Explain the water cycle.', 'Four main stages: 1. Evaporation (water turns to vapor), 2. Condensation (vapor forms clouds), 3. Precipitation (rain/snow/hail), 4. Collection (rivers, lakes, aquifers).'),
  ('mathematics', 'quadratics', 'What is the quadratic formula?', 'For ax^2 + bx + c = 0, x = (-b +/- sqrt(b^2 - 4ac)) / (2a). The discriminant (b^2 - 4ac) determines real vs complex roots.'),
  ('history', 'indus valley', 'What was the Indus Valley Civilization?', 'Bronze Age civilization (3300-1300 BCE) known for planned grid cities, drainage systems (Harappa, Mohenjo-daro), crafts, and Mesopotamian trade.')
) AS v(subject, topic, question, answer)
WHERE NOT EXISTS (
  SELECT 1 FROM public.tutorbot_qa t WHERE t.subject = v.subject AND t.topic = v.topic
);
