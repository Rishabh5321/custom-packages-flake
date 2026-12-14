/* Flutter's Linux embedder always sets enable_impeller = TRUE when it creates
 * the project, and release builds compile out the FLUTTER_ENGINE_SWITCHES
 * escape hatch. Impeller's Linux backend is known to be janky, so interpose
 * the getter and hand the engine a project with Impeller disabled.
 *
 * gboolean is gint (int) in GLib's ABI; this file intentionally avoids a GLib
 * dependency so it can be built with nothing but a C compiler. */

typedef struct _FlDartProject FlDartProject;

int fl_dart_project_get_enable_impeller(FlDartProject *project) {
    (void)project;
    return 0;
}
