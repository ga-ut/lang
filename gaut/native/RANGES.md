# Explicit parallel ranges

Use [ranges.gaut](ranges.gaut) to divide independent work into contiguous
ranges on Apple Silicon macOS. The caller chooses the work, the number of
child processes and the bytes reserved for each result. The module waits
for the children and merges their results in range order.

## Try a sum

From the repository root, run the [sum](../examples/range-sum/sum.gaut)
and the [range checks](../examples/range-sum/check/check.gaut). Both
commands return status zero on success.

```sh
./dist/gaut run gaut/examples/range-sum
./dist/gaut run gaut/examples/range-sum/check
```

The example sums the integers from 0 through 1,000,002. Each child writes
one 8-byte partial sum. Only the parent updates the total.

```gaut
memory total 8;
store64(0, total);
let jobs = ranges.limit(process.cpu_count(text.active_key()), 4);
let status = ranges.run(total, 1000003, jobs, 8);
```

The [project](../examples/range-sum/gaut.project) binds `task` to
`sum.gaut`. [Gaut Disk](../../tools/disk/gaut.project) uses exactly the
same runner and process adapter with `task` bound to its directory
walker and ordered hard-link accounting. These are ordinary module names.
The compiler checks calls and argument counts using draft 0.5 rules.
One project selects one pair of task functions for this runner.

## Task contract

- `task.work(context, first, end, result)` runs in a child for the
  half-open range `[first, end)`. Return zero for success. Every nonzero
  word signals failure, including 256. Treat the input as a snapshot.
  Writes to ordinary private memory stay in the child. Write the partial
  result into the supplied slot and keep within the chosen byte count.
- `task.merge(context, result)` runs in the parent once per successful
  range, only after **all** children have succeeded. Consume the result
  immediately. Return zero to continue or a nonzero word to stop. Keep
  no addresses into the result mapping after the call.

The caller must establish that the ranges can run independently. The
module cannot roll back file writes, changes to other shared memory or
other external effects. It does not check application-specific offsets
within a slot. Neither task function can call back into `ranges.run`,
since draft 0.5 rejects call cycles.

## Execution and failure

`ranges.run(context, count, jobs, stride)` covers `[0, count)` exactly
once. Range sizes differ by at most one. For ten items and three jobs,
the ranges are `[0, 3)`, `[3, 6)` and `[6, 10)`.

- Pass 1–16 jobs and at least one item per job. The optional
  `ranges.limit(active, requested)` caps a requested count at the active
  logical CPU count and 16, with a minimum of one. The caller decides
  whether to invoke the runner. One job still creates one child.
- `stride` must be a positive multiple of eight below 2^60. This bounds
  multiplication even at 16 jobs. The [macOS adapter](../adapters/macos/process.gaut)
  maps `jobs * stride` zero-filled shared bytes for the duration of the
  call. All children inherit the mapping and each receives a distinct
  slot. The runner waits for every started child even if a later fork
  fails, then releases the mapping after processing the results.

| Status | Parent state | Caller action |
| --- | --- | --- |
| 0 | Every range merged and the mapping was released | Use the result |
| 1 | Invalid request, mapping failure, launch failure or failed child/wait. No merge ran | Retry only if external effects permit it |
| 2 | Merge or cleanup failed. Some or all results may already be committed | Discard the aggregate. Do not add the same work again |

Disk uses the sequential walker for a narrow tree or a one-job budget.
It can retry a failed batch before merging because children only inspect
directory entries and record results. Hard links are resolved by the
parent in traversal order.
