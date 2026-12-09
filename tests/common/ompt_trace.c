/* OMPT tool: prints one line per kernel submission and per data operation, so the
 * harness can count launches and bytes moved without trusting the test program.
 * Loaded with OMP_TOOL_LIBRARIES. Prefers the EMI callbacks (OpenMP 5.1), falls
 * back to the 5.0 ones. */
#include <omp-tools.h>
#include <stdio.h>

static void out_op(int op, size_t bytes) { fprintf(stderr, "@@OMPT|dataop|%d|%zu\n", op, bytes); }

static void submit_emi(ompt_scope_endpoint_t ep, ompt_data_t *td, ompt_id_t *hid, unsigned int nteams) {
  if (ep == ompt_scope_begin) fprintf(stderr, "@@OMPT|submit|%u\n", nteams);
}
static void dataop_emi(ompt_scope_endpoint_t ep, ompt_data_t *ttd, ompt_data_t *td, ompt_id_t *hid,
                       ompt_target_data_op_t op, void *src, int sdev, void *dst, int ddev, size_t bytes,
                       const void *ra) {
  if (ep == ompt_scope_begin) out_op((int)op, bytes);
}
static void submit_old(ompt_id_t tid, ompt_id_t hid, unsigned int nteams) {
  fprintf(stderr, "@@OMPT|submit|%u\n", nteams);
}
static void dataop_old(ompt_id_t tid, ompt_id_t hid, ompt_target_data_op_t op, void *src, int sdev, void *dst,
                       int ddev, size_t bytes, const void *ra) {
  out_op((int)op, bytes);
}
static void dev_init(int num, const char *type, ompt_device_t *dev, ompt_function_lookup_t lookup, const char *doc) {
  fprintf(stderr, "@@OMPT|device|%d|%s\n", num, type ? type : "");
}

static int ok(ompt_set_result_t r) { return r == ompt_set_always || r == ompt_set_sometimes || r == ompt_set_sometimes_paired; }

static int tool_init(ompt_function_lookup_t lookup, int initial_device_num, ompt_data_t *tool_data) {
  ompt_set_callback_t set = (ompt_set_callback_t)lookup("ompt_set_callback");
  if (!set) return 0;
  int s = ok(set(ompt_callback_target_submit_emi, (ompt_callback_t)submit_emi));
  if (!s) s = ok(set(ompt_callback_target_submit, (ompt_callback_t)submit_old));
  int d = ok(set(ompt_callback_target_data_op_emi, (ompt_callback_t)dataop_emi));
  if (!d) d = ok(set(ompt_callback_target_data_op, (ompt_callback_t)dataop_old));
  set(ompt_callback_device_initialize, (ompt_callback_t)dev_init);
  fprintf(stderr, "@@OMPT|init|submit=%d|dataop=%d\n", s, d);
  return 1;
}
static void tool_fini(ompt_data_t *tool_data) {}

ompt_start_tool_result_t *ompt_start_tool(unsigned int omp_version, const char *runtime_version) {
  static ompt_start_tool_result_t r = {tool_init, tool_fini, {0}};
  return &r;
}
