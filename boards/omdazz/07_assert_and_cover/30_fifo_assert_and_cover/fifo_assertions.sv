`include "config.vh"

`ifndef __ICARUS__

module fifo_assertions
# (
  parameter width         = 8,
            depth         = 2,
            pointer_width = $clog2 (depth),
            counter_width = $clog2 (depth + 1),
            max_ptr       = depth - 1
)
(
  input               clk,
  input               rst,
  input               push,
  input               pop,
  input [width - 1:0] write_data,
  input [width - 1:0] read_data,
  input               empty,
  input               full,

  // The internal signals

  input [counter_width - 1:0] cnt,
  input [pointer_width - 1:0] wr_ptr,
  input [pointer_width - 1:0] rd_ptr
);

  default clocking cb @(posedge clk); endclocking
  // Live reset aborts pending attempts. Sampled reset blocks starts on an NBA release edge.
  default disable iff (rst || $sampled(rst));

  //--------------------------------------------------------------------------
  // The simplest cover property and assert property

  observe_push:
    cover property
      (push);

  assert_fifo_after_push_is_not_empty:
    assert property
      (push |-> ##1 ~ empty);

  assert_fifo_after_pop_is_not_full:
    assert property
      (pop |-> ##1 ~ full);

  //--------------------------------------------------------------------------
  // Consequitive action

  observe_two_pushes_back_to_back:
    cover property
      (push ##1 push);

  observe_two_pushes_three_cycles_apart:
    cover property
      (push ##3 push);

  observe_push_and_pop_from_0_till_3_cycles_apart:
    cover property
      (push ##[0:3] pop);

  observe_push_push_full:
    cover property
      (push ##1 push ##1 full);

  assert_push_into_empty_then_pop_without_push_results_in_empty_fifo:
    assert property
      (empty & push ##1 pop & ~ push |-> ##1 empty);

  assert_pop_from_full_then_push_without_pop_results_in_full_fifo:
    assert property
      (full & pop ##1 push & ~ pop |-> ##1 full);

  //--------------------------------------------------------------------------
  // Repetitions

  // Same as: push ##1 push ##1 push ##1 pop

  observe_3_pushes_back_to_back_using_repetitions_then_pop:
    cover property
      (push [*3] ##1 pop);

  observe_from_3_to_5_pushes_back_to_back_then_pop:
    cover property
      (disable iff (rst || $sampled(rst) || depth < 5)
        push [*3:5] ##1 pop);

  assert_3_pushes_into_empty_fifo_without_pops_results_in_counter_equal_3:
    assert property
      (disable iff (rst || $sampled(rst) || depth < 3)
        empty ##0 (push & ~ pop) [*3] |-> ##1 cnt == 3);

  //--------------------------------------------------------------------------
  // Sequence "or" and "and"

  assert_push_pop_or_pop_push_do_not_change_non_empty_non_full_status:
    assert property
      (~ empty & ~ full
       ##0
       ( push & ~ pop  ##1 pop  & ~ push
         or
         pop  & ~ push ##1 push & ~ pop )
       |-> ##1
       ~ empty & ~ full);

  //--------------------------------------------------------------------------

  sequence seq101001 (sig);
    sig ##1 ~ sig ##1 sig ##1 ~ sig [*2] ##1 sig;
  endsequence

  sequence seq110001 (sig);
    sig [*2] ##1 ~ sig [*3] ##1 sig;
  endsequence

  sequence three_pushes_and_three_pops;
    ~ empty & ~ full ##0 (seq101001 (push) and seq110001 (pop));
  endsequence

  assert_3_pushes_with_gaps_in_parallel_with_3_pops_with_gaps_do_not_change_non_empty_non_full_status:
    assert property
      (three_pushes_and_three_pops |-> ##1 ~ empty & ~ full);

  observed_3_pushes_with_gaps_in_parallel_with_3_pops_with_gaps:
    cover property
      (three_pushes_and_three_pops);

  //--------------------------------------------------------------------------
  // Pushes with "goto repetitions" and "throughout"

  three_non_consequitive_pushes_without_pops_result_in_cnt_3_and_non_empty:
    assert property
      (disable iff (rst || $sampled(rst) || depth < 3)
       ~ pop throughout (empty and push [->3]) |-> ##1 ~ empty & cnt == 3);

  //--------------------------------------------------------------------------
  // Using properties with local variables

  property prop_head_after_push_in_empty_fifo_gets_the_same_data;
    logic [width - 1:0] data;
    (push & empty, data = write_data)
    |-> ##1
    ~ empty & read_data == data;
  endproperty

  check_that_head_after_push_in_empty_fifo_gets_the_same_data:
    assert property
      (prop_head_after_push_in_empty_fifo_gets_the_same_data);

  // The preceding property establishes the first word. Each cycle without
  // a pop preserves it, including any number of further pushes and stalls.
  check_that_head_after_n_push_in_empty_fifo_without_pops_gets_correct_data:
    assert property
      (~ empty & ~ pop |-> ##1 ~ empty & $stable (read_data));

endmodule

`endif // `ifndef __ICARUS__
