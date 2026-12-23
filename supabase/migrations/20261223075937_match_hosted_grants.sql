SET local check_function_bodies = off;

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON SEQUENCES FROM "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON SEQUENCES FROM "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON SEQUENCES FROM "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON FUNCTIONS FROM "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON FUNCTIONS FROM "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON FUNCTIONS FROM "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON TABLES FROM "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON TABLES FROM "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON TABLES FROM "service_role";

REVOKE ALL ON FUNCTION "public"."handle_new_auth_user"() FROM "anon";

REVOKE ALL ON FUNCTION "public"."handle_new_auth_user"() FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."handle_new_auth_user"() FROM "service_role";

REVOKE ALL ON FUNCTION "public"."is_blocked_either_direction"(uuid, uuid) FROM "anon";

REVOKE ALL ON FUNCTION "public"."is_blocked_either_direction"(uuid, uuid) FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."is_blocked_either_direction"(uuid, uuid) FROM "service_role";

REVOKE ALL ON FUNCTION "public"."recalc_place_metrics"(uuid) FROM "anon";

REVOKE ALL ON FUNCTION "public"."recalc_place_metrics"(uuid) FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."recalc_place_metrics"(uuid) FROM "service_role";

REVOKE ALL ON FUNCTION "public"."remove_follows_on_block"() FROM "anon";

REVOKE ALL ON FUNCTION "public"."remove_follows_on_block"() FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."remove_follows_on_block"() FROM "service_role";

REVOKE ALL ON FUNCTION "public"."rls_auto_enable"() FROM "anon";

REVOKE ALL ON FUNCTION "public"."rls_auto_enable"() FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."rls_auto_enable"() FROM "service_role";

REVOKE ALL ON FUNCTION "public"."trg_posts_count"() FROM "anon";

REVOKE ALL ON FUNCTION "public"."trg_posts_count"() FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."trg_posts_count"() FROM "service_role";

REVOKE ALL ON FUNCTION "public"."trg_reactions_count"() FROM "anon";

REVOKE ALL ON FUNCTION "public"."trg_reactions_count"() FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."trg_reactions_count"() FROM "service_role";

REVOKE ALL ON FUNCTION "public"."trg_saves_count"() FROM "anon";

REVOKE ALL ON FUNCTION "public"."trg_saves_count"() FROM "authenticated";

REVOKE ALL ON FUNCTION "public"."trg_saves_count"() FROM "service_role";

CREATE EVENT TRIGGER "ensure_rls"
  ON ddl_command_end
  WHEN TAG IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
  EXECUTE FUNCTION "public"."rls_auto_enable"();

REVOKE ALL ON TABLE "public"."blocks" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."blocks" TO "anon";

REVOKE ALL ON TABLE "public"."blocks" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."blocks" TO "service_role";

REVOKE ALL ON TABLE "public"."comments" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."comments" TO "anon";

REVOKE ALL ON TABLE "public"."comments" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."comments" TO "service_role";

REVOKE ALL ON TABLE "public"."datasets" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."datasets" TO "anon";

REVOKE ALL ON TABLE "public"."datasets" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."datasets" TO "service_role";

REVOKE ALL ON TABLE "public"."follows" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."follows" TO "anon";

REVOKE ALL ON TABLE "public"."follows" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."follows" TO "service_role";

REVOKE ALL ON TABLE "public"."hidden_posts" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."hidden_posts" TO "anon";

REVOKE ALL ON TABLE "public"."hidden_posts" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."hidden_posts" TO "service_role";

REVOKE ALL ON TABLE "public"."notifications" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."notifications" TO "anon";

REVOKE ALL ON TABLE "public"."notifications" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."notifications" TO "authenticated";

REVOKE ALL ON TABLE "public"."notifications" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."notifications" TO "service_role";

REVOKE ALL ON TABLE "public"."places" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."places" TO "anon";

REVOKE ALL ON TABLE "public"."places" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."places" TO "authenticated";

REVOKE ALL ON TABLE "public"."places" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."places" TO "service_role";

REVOKE ALL ON TABLE "public"."post_photos" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."post_photos" TO "anon";

REVOKE ALL ON TABLE "public"."post_photos" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."post_photos" TO "service_role";

REVOKE ALL ON TABLE "public"."post_points" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."post_points" TO "anon";

REVOKE ALL ON TABLE "public"."post_points" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."post_points" TO "service_role";

REVOKE ALL ON TABLE "public"."post_subscriptions" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."post_subscriptions" TO "anon";

REVOKE ALL ON TABLE "public"."post_subscriptions" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."post_subscriptions" TO "service_role";

REVOKE ALL ON TABLE "public"."posts" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."posts" TO "anon";

REVOKE ALL ON TABLE "public"."posts" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."posts" TO "service_role";

REVOKE ALL ON TABLE "public"."reactions" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."reactions" TO "anon";

REVOKE ALL ON TABLE "public"."reactions" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."reactions" TO "service_role";

REVOKE ALL ON TABLE "public"."saves" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."saves" TO "anon";

REVOKE ALL ON TABLE "public"."saves" FROM "service_role";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."saves" TO "service_role";

REVOKE ALL ON TABLE "public"."users" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."users" TO "anon";

REVOKE ALL ON TABLE "public"."users" FROM "authenticated";

REVOKE ALL ("avatar_url") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("avatar_url"), UPDATE ("avatar_url") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("bio") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("bio"), UPDATE ("bio") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("confirmed_age") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("confirmed_age") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("created_at") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("created_at") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("display_name") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("display_name"), UPDATE ("display_name") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("id") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("id") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("language_preference") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("language_preference"), UPDATE ("language_preference") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("location_preference") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("location_preference"), UPDATE ("location_preference") ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ("role") ON TABLE "public"."users" FROM "authenticated";

GRANT SELECT ("role") ON TABLE "public"."users" TO "authenticated";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."users" TO "authenticated";

REVOKE ALL ON TABLE "public"."users" FROM "service_role";

GRANT INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."users" TO "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLES TO "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLES TO "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLES TO "service_role";

