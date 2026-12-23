create extension if not exists postgis with schema public;



SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;


CREATE SCHEMA IF NOT EXISTS "public";


ALTER SCHEMA "public" OWNER TO "pg_database_owner";


COMMENT ON SCHEMA "public" IS 'standard public schema';



CREATE OR REPLACE FUNCTION "public"."handle_new_auth_user"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
BEGIN
  INSERT INTO public.users (id, email, display_name, confirmed_age)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'New user'),
    false
  );
  RETURN NEW;
END;
$$;


ALTER FUNCTION "public"."handle_new_auth_user"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."is_blocked_either_direction"("user_a" "uuid", "user_b" "uuid") RETURNS boolean
    LANGUAGE "sql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  SELECT EXISTS (
    SELECT 1 FROM blocks
    WHERE (blocker_id = user_a AND blocked_id = user_b)
       OR (blocker_id = user_b AND blocked_id = user_a)
  );
$$;


ALTER FUNCTION "public"."is_blocked_either_direction"("user_a" "uuid", "user_b" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."recalc_place_metrics"("p_place_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
BEGIN
  UPDATE places
  SET popularity_score = (post_count * 2) + (total_upvotes * 1) + (save_count * 3),
      heatmap_weight = (post_count * 2) + (total_upvotes * 1) + (save_count * 3)
  WHERE id = p_place_id;
END;
$$;


ALTER FUNCTION "public"."recalc_place_metrics"("p_place_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."remove_follows_on_block"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
BEGIN
  DELETE FROM follows
  WHERE (follower_id = NEW.blocker_id AND following_id = NEW.blocked_id)
     OR (follower_id = NEW.blocked_id AND following_id = NEW.blocker_id);
  RETURN NEW;
END;
$$;


ALTER FUNCTION "public"."remove_follows_on_block"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."rls_auto_enable"() RETURNS "event_trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'pg_catalog'
    AS $$
DECLARE
  cmd record;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        EXECUTE format('alter table if exists %s enable row level security', cmd.object_identity);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$$;


ALTER FUNCTION "public"."rls_auto_enable"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."trg_posts_count"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE places SET post_count = post_count + 1 WHERE id = NEW.place_id;
    PERFORM recalc_place_metrics(NEW.place_id);
  ELSIF TG_OP = 'UPDATE' AND OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL THEN
    UPDATE places SET post_count = post_count - 1 WHERE id = NEW.place_id;
    PERFORM recalc_place_metrics(NEW.place_id);
  END IF;
  RETURN NEW;
END;
$$;


ALTER FUNCTION "public"."trg_posts_count"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."trg_reactions_count"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
DECLARE
  v_place_id uuid;
BEGIN
  IF TG_OP = 'INSERT' AND NEW.type = 'upvote' THEN
    SELECT place_id INTO v_place_id FROM posts WHERE id = NEW.post_id;
    UPDATE places SET total_upvotes = total_upvotes + 1 WHERE id = v_place_id;
    PERFORM recalc_place_metrics(v_place_id);
  ELSIF TG_OP = 'DELETE' AND OLD.type = 'upvote' THEN
    SELECT place_id INTO v_place_id FROM posts WHERE id = OLD.post_id;
    UPDATE places SET total_upvotes = total_upvotes - 1 WHERE id = v_place_id;
    PERFORM recalc_place_metrics(v_place_id);
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;


ALTER FUNCTION "public"."trg_reactions_count"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."trg_saves_count"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
BEGIN
  IF TG_OP = 'INSERT' AND NEW.place_id IS NOT NULL THEN
    UPDATE places SET save_count = save_count + 1 WHERE id = NEW.place_id;
    PERFORM recalc_place_metrics(NEW.place_id);
  ELSIF TG_OP = 'DELETE' AND OLD.place_id IS NOT NULL THEN
    UPDATE places SET save_count = save_count - 1 WHERE id = OLD.place_id;
    PERFORM recalc_place_metrics(OLD.place_id);
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;


ALTER FUNCTION "public"."trg_saves_count"() OWNER TO "postgres";

SET default_tablespace = '';

SET default_table_access_method = "heap";


CREATE TABLE IF NOT EXISTS "public"."blocks" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "blocker_id" "uuid" NOT NULL,
    "blocked_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "blocks_no_self_block" CHECK (("blocker_id" <> "blocked_id"))
);


ALTER TABLE "public"."blocks" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."comments" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "content" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "deleted_at" timestamp with time zone
);


ALTER TABLE "public"."comments" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."datasets" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "name" "text" NOT NULL,
    "description" "text",
    "geojson_url" "text" NOT NULL,
    "is_visible_default" boolean DEFAULT false NOT NULL,
    "layer_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."datasets" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."follows" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "follower_id" "uuid" NOT NULL,
    "following_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "follows_no_self_follow" CHECK (("follower_id" <> "following_id"))
);


ALTER TABLE "public"."follows" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."hidden_posts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "post_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."hidden_posts" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."notifications" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "type" "text" NOT NULL,
    "actor_id" "uuid",
    "reference_id" "uuid",
    "is_read" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "notifications_type_values" CHECK (("type" = ANY (ARRAY['follow'::"text", 'comment'::"text", 'reaction'::"text", 'repost'::"text", 'verification'::"text"])))
);


ALTER TABLE "public"."notifications" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."places" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "place_id" "text" NOT NULL,
    "place_name" "text" NOT NULL,
    "coordinates" "public"."geometry"(Point,4326) NOT NULL,
    "is_community_named" boolean DEFAULT false NOT NULL,
    "is_featured" boolean DEFAULT false NOT NULL,
    "categories" "text"[] DEFAULT '{}'::"text"[],
    "post_count" integer DEFAULT 0 NOT NULL,
    "total_upvotes" integer DEFAULT 0 NOT NULL,
    "save_count" integer DEFAULT 0 NOT NULL,
    "verified_count" integer DEFAULT 0 NOT NULL,
    "popularity_score" integer DEFAULT 0 NOT NULL,
    "heatmap_weight" double precision DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."places" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."post_photos" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "url" "text" NOT NULL,
    "order_index" integer DEFAULT 0 NOT NULL
);


ALTER TABLE "public"."post_photos" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."post_points" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "place_id" "uuid" NOT NULL,
    "place_name" "text" NOT NULL,
    "coordinates" "public"."geometry"(Point,4326) NOT NULL,
    "is_community_named" boolean DEFAULT false NOT NULL,
    "order_index" integer NOT NULL,
    CONSTRAINT "post_points_max_five" CHECK ((("order_index" >= 0) AND ("order_index" <= 4)))
);


ALTER TABLE "public"."post_points" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."post_subscriptions" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "post_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."post_subscriptions" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."posts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "place_id" "uuid" NOT NULL,
    "content" "text" NOT NULL,
    "vibe_tags" "text"[] DEFAULT '{}'::"text"[],
    "time_of_day" "text",
    "repost_of" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "posts_time_of_day_values" CHECK (("time_of_day" = ANY (ARRAY['morning'::"text", 'afternoon'::"text", 'evening'::"text", 'night'::"text", 'late night'::"text"])))
);

ALTER TABLE ONLY "public"."posts" FORCE ROW LEVEL SECURITY;


ALTER TABLE "public"."posts" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."reactions" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "type" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "reactions_type_values" CHECK (("type" = ANY (ARRAY['upvote'::"text", 'downvote'::"text"])))
);


ALTER TABLE "public"."reactions" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."saves" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "post_id" "uuid",
    "place_id" "uuid",
    CONSTRAINT "saves_exactly_one_target" CHECK (((("post_id" IS NOT NULL) AND ("place_id" IS NULL)) OR (("post_id" IS NULL) AND ("place_id" IS NOT NULL))))
);


ALTER TABLE "public"."saves" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."users" (
    "id" "uuid" NOT NULL,
    "email" "text" NOT NULL,
    "display_name" "text",
    "bio" "text",
    "avatar_url" "text",
    "location_preference" "text",
    "language_preference" "text" DEFAULT 'en'::"text",
    "role" "text" DEFAULT 'user'::"text" NOT NULL,
    "confirmed_age" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "date_of_birth" "date",
    "tos_accepted_at" timestamp with time zone,
    "signup_country" "text",
    CONSTRAINT "users_role_check" CHECK (("role" = ANY (ARRAY['user'::"text", 'moderator'::"text", 'admin'::"text"])))
);


ALTER TABLE "public"."users" OWNER TO "postgres";


ALTER TABLE ONLY "public"."blocks"
    ADD CONSTRAINT "blocks_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."blocks"
    ADD CONSTRAINT "blocks_unique_pair" UNIQUE ("blocker_id", "blocked_id");



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."datasets"
    ADD CONSTRAINT "datasets_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."follows"
    ADD CONSTRAINT "follows_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."follows"
    ADD CONSTRAINT "follows_unique_pair" UNIQUE ("follower_id", "following_id");



ALTER TABLE ONLY "public"."hidden_posts"
    ADD CONSTRAINT "hidden_posts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."hidden_posts"
    ADD CONSTRAINT "hidden_posts_unique_per_user" UNIQUE ("user_id", "post_id");



ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."places"
    ADD CONSTRAINT "places_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."places"
    ADD CONSTRAINT "places_place_id_key" UNIQUE ("place_id");



ALTER TABLE ONLY "public"."post_photos"
    ADD CONSTRAINT "post_photos_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."post_points"
    ADD CONSTRAINT "post_points_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."post_points"
    ADD CONSTRAINT "post_points_unique_order" UNIQUE ("post_id", "order_index");



ALTER TABLE ONLY "public"."post_subscriptions"
    ADD CONSTRAINT "post_subscriptions_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."post_subscriptions"
    ADD CONSTRAINT "post_subscriptions_unique_per_user" UNIQUE ("user_id", "post_id");



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "posts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_one_per_user_per_post" UNIQUE ("post_id", "user_id");



ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."saves"
    ADD CONSTRAINT "saves_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_email_key" UNIQUE ("email");



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_pkey" PRIMARY KEY ("id");



CREATE INDEX "idx_blocks_blocked_id" ON "public"."blocks" USING "btree" ("blocked_id");



CREATE INDEX "idx_blocks_blocker_id" ON "public"."blocks" USING "btree" ("blocker_id");



CREATE INDEX "idx_comments_post_id" ON "public"."comments" USING "btree" ("post_id");



CREATE INDEX "idx_follows_follower_id" ON "public"."follows" USING "btree" ("follower_id");



CREATE INDEX "idx_follows_following_id" ON "public"."follows" USING "btree" ("following_id");



CREATE INDEX "idx_notifications_user_id" ON "public"."notifications" USING "btree" ("user_id");



CREATE INDEX "idx_places_categories" ON "public"."places" USING "gin" ("categories");



CREATE INDEX "idx_places_coordinates" ON "public"."places" USING "gist" ("coordinates");



CREATE INDEX "idx_places_heatmap_weight" ON "public"."places" USING "btree" ("heatmap_weight" DESC);



CREATE INDEX "idx_places_is_community_named" ON "public"."places" USING "btree" ("is_community_named") WHERE ("is_community_named" = true);



CREATE INDEX "idx_places_is_featured" ON "public"."places" USING "btree" ("is_featured") WHERE ("is_featured" = true);



CREATE INDEX "idx_places_popularity_score" ON "public"."places" USING "btree" ("popularity_score" DESC);



CREATE INDEX "idx_post_points_is_community_named" ON "public"."post_points" USING "btree" ("is_community_named") WHERE ("is_community_named" = true);



CREATE INDEX "idx_post_points_post_id" ON "public"."post_points" USING "btree" ("post_id");



CREATE INDEX "idx_posts_created_at" ON "public"."posts" USING "btree" ("created_at" DESC);



CREATE INDEX "idx_posts_place_id" ON "public"."posts" USING "btree" ("place_id");



CREATE INDEX "idx_posts_user_id" ON "public"."posts" USING "btree" ("user_id");



CREATE INDEX "idx_posts_vibe_tags" ON "public"."posts" USING "gin" ("vibe_tags");



CREATE INDEX "idx_reactions_post_id" ON "public"."reactions" USING "btree" ("post_id");



CREATE INDEX "idx_saves_user_id" ON "public"."saves" USING "btree" ("user_id");



CREATE OR REPLACE TRIGGER "posts_count_trigger" AFTER INSERT OR UPDATE ON "public"."posts" FOR EACH ROW EXECUTE FUNCTION "public"."trg_posts_count"();



CREATE OR REPLACE TRIGGER "reactions_count_trigger" AFTER INSERT OR DELETE ON "public"."reactions" FOR EACH ROW EXECUTE FUNCTION "public"."trg_reactions_count"();



CREATE OR REPLACE TRIGGER "saves_count_trigger" AFTER INSERT OR DELETE ON "public"."saves" FOR EACH ROW EXECUTE FUNCTION "public"."trg_saves_count"();



CREATE OR REPLACE TRIGGER "trg_remove_follows_on_block" AFTER INSERT ON "public"."blocks" FOR EACH ROW EXECUTE FUNCTION "public"."remove_follows_on_block"();



ALTER TABLE ONLY "public"."blocks"
    ADD CONSTRAINT "blocks_blocked_id_fkey" FOREIGN KEY ("blocked_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."blocks"
    ADD CONSTRAINT "blocks_blocker_id_fkey" FOREIGN KEY ("blocker_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."follows"
    ADD CONSTRAINT "follows_follower_id_fkey" FOREIGN KEY ("follower_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."follows"
    ADD CONSTRAINT "follows_following_id_fkey" FOREIGN KEY ("following_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."hidden_posts"
    ADD CONSTRAINT "hidden_posts_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."hidden_posts"
    ADD CONSTRAINT "hidden_posts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_actor_id_fkey" FOREIGN KEY ("actor_id") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."post_photos"
    ADD CONSTRAINT "post_photos_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."post_points"
    ADD CONSTRAINT "post_points_place_id_fkey" FOREIGN KEY ("place_id") REFERENCES "public"."places"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."post_points"
    ADD CONSTRAINT "post_points_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."post_subscriptions"
    ADD CONSTRAINT "post_subscriptions_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."post_subscriptions"
    ADD CONSTRAINT "post_subscriptions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "posts_place_id_fkey" FOREIGN KEY ("place_id") REFERENCES "public"."places"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "posts_repost_of_fkey" FOREIGN KEY ("repost_of") REFERENCES "public"."posts"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "posts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."saves"
    ADD CONSTRAINT "saves_place_id_fkey" FOREIGN KEY ("place_id") REFERENCES "public"."places"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."saves"
    ADD CONSTRAINT "saves_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."saves"
    ADD CONSTRAINT "saves_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_id_fkey" FOREIGN KEY ("id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE "public"."blocks" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "blocks_delete_own" ON "public"."blocks" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "blocker_id"));



CREATE POLICY "blocks_insert_own" ON "public"."blocks" FOR INSERT TO "authenticated" WITH CHECK ((("auth"."uid"() = "blocker_id") AND ("blocker_id" <> "blocked_id")));



CREATE POLICY "blocks_select_own" ON "public"."blocks" FOR SELECT TO "authenticated" USING (("auth"."uid"() = "blocker_id"));



ALTER TABLE "public"."comments" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "comments_delete_own" ON "public"."comments" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "comments_insert_own" ON "public"."comments" FOR INSERT TO "authenticated" WITH CHECK ((("auth"."uid"() = "user_id") AND (EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "comments"."post_id") AND ("posts"."deleted_at" IS NULL)))) AND (NOT (EXISTS ( SELECT 1
   FROM "public"."blocks"
  WHERE ((("blocks"."blocker_id" = "auth"."uid"()) AND ("blocks"."blocked_id" = ( SELECT "posts"."user_id"
           FROM "public"."posts"
          WHERE ("posts"."id" = "comments"."post_id")))) OR (("blocks"."blocker_id" = ( SELECT "posts"."user_id"
           FROM "public"."posts"
          WHERE ("posts"."id" = "comments"."post_id"))) AND ("blocks"."blocked_id" = "auth"."uid"()))))))));



CREATE POLICY "comments_select_not_deleted" ON "public"."comments" FOR SELECT USING ((("deleted_at" IS NULL) AND (NOT "public"."is_blocked_either_direction"("auth"."uid"(), "user_id"))));



CREATE POLICY "comments_update_own" ON "public"."comments" FOR UPDATE TO "authenticated" USING ((("auth"."uid"() = "user_id") AND ("deleted_at" IS NULL))) WITH CHECK (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."datasets" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "datasets_select_all" ON "public"."datasets" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "datasets_write_admin_only" ON "public"."datasets" USING ((EXISTS ( SELECT 1
   FROM "public"."users"
  WHERE (("users"."id" = "auth"."uid"()) AND ("users"."role" = 'admin'::"text"))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."users"
  WHERE (("users"."id" = "auth"."uid"()) AND ("users"."role" = 'admin'::"text")))));



ALTER TABLE "public"."follows" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "follows_delete_own" ON "public"."follows" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "follower_id"));



CREATE POLICY "follows_insert_own" ON "public"."follows" FOR INSERT TO "authenticated" WITH CHECK ((("auth"."uid"() = "follower_id") AND ("follower_id" <> "following_id") AND (NOT (EXISTS ( SELECT 1
   FROM "public"."blocks"
  WHERE ((("blocks"."blocker_id" = "follows"."follower_id") AND ("blocks"."blocked_id" = "follows"."following_id")) OR (("blocks"."blocker_id" = "follows"."following_id") AND ("blocks"."blocked_id" = "follows"."follower_id"))))))));



CREATE POLICY "follows_select_all" ON "public"."follows" FOR SELECT USING (((NOT "public"."is_blocked_either_direction"("auth"."uid"(), "follower_id")) AND (NOT "public"."is_blocked_either_direction"("auth"."uid"(), "following_id"))));



ALTER TABLE "public"."hidden_posts" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "hidden_posts_delete_own" ON "public"."hidden_posts" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "hidden_posts_insert_own" ON "public"."hidden_posts" FOR INSERT TO "authenticated" WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "hidden_posts_select_own" ON "public"."hidden_posts" FOR SELECT TO "authenticated" USING (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."notifications" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "notifications_delete_own" ON "public"."notifications" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "notifications_select_own" ON "public"."notifications" FOR SELECT TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "notifications_update_own" ON "public"."notifications" FOR UPDATE TO "authenticated" USING (("auth"."uid"() = "user_id")) WITH CHECK (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."places" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "places_select_all" ON "public"."places" FOR SELECT TO "authenticated" USING (true);



ALTER TABLE "public"."post_photos" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "post_photos_delete_own_post" ON "public"."post_photos" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_photos"."post_id") AND ("posts"."user_id" = "auth"."uid"())))));



CREATE POLICY "post_photos_insert_own_post" ON "public"."post_photos" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_photos"."post_id") AND ("posts"."user_id" = "auth"."uid"()) AND ("posts"."deleted_at" IS NULL)))));



CREATE POLICY "post_photos_select_all" ON "public"."post_photos" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "post_photos_update_own_post" ON "public"."post_photos" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_photos"."post_id") AND ("posts"."user_id" = "auth"."uid"()) AND ("posts"."deleted_at" IS NULL))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_photos"."post_id") AND ("posts"."user_id" = "auth"."uid"()) AND ("posts"."deleted_at" IS NULL)))));



ALTER TABLE "public"."post_points" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "post_points_delete_own_post" ON "public"."post_points" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_points"."post_id") AND ("posts"."user_id" = "auth"."uid"())))));



CREATE POLICY "post_points_insert_own_post" ON "public"."post_points" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_points"."post_id") AND ("posts"."user_id" = "auth"."uid"()) AND ("posts"."deleted_at" IS NULL)))));



CREATE POLICY "post_points_select_all" ON "public"."post_points" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "post_points_update_own_post" ON "public"."post_points" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_points"."post_id") AND ("posts"."user_id" = "auth"."uid"()) AND ("posts"."deleted_at" IS NULL))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "post_points"."post_id") AND ("posts"."user_id" = "auth"."uid"()) AND ("posts"."deleted_at" IS NULL)))));



ALTER TABLE "public"."post_subscriptions" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "post_subscriptions_delete_own" ON "public"."post_subscriptions" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "post_subscriptions_insert_own" ON "public"."post_subscriptions" FOR INSERT TO "authenticated" WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "post_subscriptions_select_own" ON "public"."post_subscriptions" FOR SELECT TO "authenticated" USING (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."posts" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "posts_delete_own" ON "public"."posts" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "posts_insert_own" ON "public"."posts" FOR INSERT TO "authenticated" WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "posts_select_not_deleted" ON "public"."posts" FOR SELECT USING ((("deleted_at" IS NULL) AND (NOT "public"."is_blocked_either_direction"("auth"."uid"(), "user_id"))));



CREATE POLICY "posts_update_own" ON "public"."posts" FOR UPDATE TO "authenticated" USING ((("auth"."uid"() = "user_id") AND ("deleted_at" IS NULL))) WITH CHECK (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."reactions" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "reactions_delete_own" ON "public"."reactions" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "reactions_insert_own" ON "public"."reactions" FOR INSERT TO "authenticated" WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "reactions_select_all" ON "public"."reactions" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "reactions_update_own" ON "public"."reactions" FOR UPDATE TO "authenticated" USING (("auth"."uid"() = "user_id")) WITH CHECK (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."saves" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "saves_delete_own" ON "public"."saves" FOR DELETE TO "authenticated" USING (("auth"."uid"() = "user_id"));



CREATE POLICY "saves_insert_own" ON "public"."saves" FOR INSERT TO "authenticated" WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "saves_select_own" ON "public"."saves" FOR SELECT USING ((("auth"."uid"() = "user_id") AND (("post_id" IS NULL) OR ((EXISTS ( SELECT 1
   FROM "public"."posts"
  WHERE (("posts"."id" = "saves"."post_id") AND ("posts"."deleted_at" IS NULL)))) AND (NOT "public"."is_blocked_either_direction"("auth"."uid"(), ( SELECT "posts"."user_id"
   FROM "public"."posts"
  WHERE ("posts"."id" = "saves"."post_id"))))))));



ALTER TABLE "public"."users" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "users_select_all" ON "public"."users" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "users_update_own_not_role" ON "public"."users" FOR UPDATE USING (("auth"."uid"() = "id")) WITH CHECK ((("auth"."uid"() = "id") AND ("role" = ( SELECT "users_1"."role"
   FROM "public"."users" "users_1"
  WHERE ("users_1"."id" = "auth"."uid"())))));



GRANT USAGE ON SCHEMA "public" TO "postgres";
GRANT USAGE ON SCHEMA "public" TO "anon";
GRANT USAGE ON SCHEMA "public" TO "authenticated";
GRANT USAGE ON SCHEMA "public" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."blocks" TO "anon";
GRANT ALL ON TABLE "public"."blocks" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."blocks" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."comments" TO "anon";
GRANT ALL ON TABLE "public"."comments" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."comments" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."datasets" TO "anon";
GRANT ALL ON TABLE "public"."datasets" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."datasets" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."follows" TO "anon";
GRANT ALL ON TABLE "public"."follows" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."follows" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."hidden_posts" TO "anon";
GRANT ALL ON TABLE "public"."hidden_posts" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."hidden_posts" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."notifications" TO "anon";
GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."notifications" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."notifications" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."places" TO "anon";
GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."places" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."places" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."post_photos" TO "anon";
GRANT ALL ON TABLE "public"."post_photos" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."post_photos" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."post_points" TO "anon";
GRANT ALL ON TABLE "public"."post_points" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."post_points" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."post_subscriptions" TO "anon";
GRANT ALL ON TABLE "public"."post_subscriptions" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."post_subscriptions" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."posts" TO "anon";
GRANT ALL ON TABLE "public"."posts" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."posts" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."reactions" TO "anon";
GRANT ALL ON TABLE "public"."reactions" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."reactions" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."saves" TO "anon";
GRANT ALL ON TABLE "public"."saves" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."saves" TO "service_role";



GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."users" TO "anon";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."users" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN,UPDATE ON TABLE "public"."users" TO "service_role";



GRANT SELECT("id") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("display_name"),UPDATE("display_name") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("bio"),UPDATE("bio") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("avatar_url"),UPDATE("avatar_url") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("location_preference"),UPDATE("location_preference") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("language_preference"),UPDATE("language_preference") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("role") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("confirmed_age") ON TABLE "public"."users" TO "authenticated";



GRANT SELECT("created_at") ON TABLE "public"."users" TO "authenticated";



ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "postgres";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "postgres";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO "service_role";







