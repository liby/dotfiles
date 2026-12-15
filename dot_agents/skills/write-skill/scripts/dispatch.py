"""Dispatch one evaluation plan across all its dependent queues."""

from concurrent.futures import FIRST_COMPLETED, ThreadPoolExecutor, wait


def dispatch(trials, run, ready, *, results, workers=1):
    """Run eligible trial IDs, updating results in place and returning unstarted IDs.

    Seed results with prior grades. run(id) saves the raw record and returns
    its grade. ready(id, results) must explicitly return True to launch.
    Use distinct IDs for repetitions. With multiple workers, a decision can
    leave up to workers - 1 other trials already running.
    """
    pending = dict.fromkeys(trials)
    for trial in results:
        pending.pop(trial, None)

    running = {}
    try:
        with ThreadPoolExecutor(max_workers=workers) as pool:
            while pending or running:
                for trial in list(pending):
                    if len(running) == workers:
                        break
                    if ready(trial, results) is not True:
                        continue
                    if any(f.done() for f in running):
                        break
                    running[pool.submit(run, trial)] = trial
                    del pending[trial]
                if not running:
                    break
                done, _ = wait(running, return_when=FIRST_COMPLETED)
                for future in done:
                    results[running.pop(future)] = future.result()
    finally:
        # The pool drains on error. Keep finished siblings reusable on resume.
        for future, trial in running.items():
            if future.exception() is None:
                results[trial] = future.result()
    return list(pending)
