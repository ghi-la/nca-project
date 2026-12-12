# Qwen3.8-27B with a 64k context, from your own cluster account

Why: with the 32k limit of the TA template, 6 of the first 12 tasks of our benchmark (all fastmcp) ended with
`ContextWindowExceededError` and no patch. The limit must be **the same on both benchmarks**: if we switch, the Verified run is
repeated with 64k too. `<user>` is the short username typed in `ssh <user>@usi.ch@bre.usi.ch`.

## 0. Before starting
- Agree with Sasha (his Verified run uses 32k).
- Stop the old 32k run on the Mac, if it is still going: `pkill -f start_qwen_nca.sh; pkill -f 'mini-extra swebench'`
  (this stops **every** mini-swe-agent run on this Mac).
- VPN on, Mac plugged in, Docker running.

## 1. Copy the script to the cluster (Mac)
    cd ~/USI/NCA/nca-project
    scp scratch/agent/serve_qwen_64k.slurm <user>@usi.ch@bre.usi.ch:

## 2. Start the server (cluster)
    ssh <user>@usi.ch@bre.usi.ch
    sbatch serve_qwen_64k.slurm
    squeue --me -o "%j %T %N %L"        # name, state, node, time left
    tail -f qwen64-*.err                # wait for "Application startup complete", then Ctrl+C

The first start also installs vLLM in `/scratch/nca-course/$USER`, so it takes longer. If it stops:
- `cannot write to ...`: submit with `sbatch --export=ALL,NCA_DIR=<a folder of yours> serve_qwen_64k.slurm`;
- out of memory, or "KV cache": 64k does not fit; try `sbatch --export=ALL,MAX_MODEL_LEN=49152 serve_qwen_64k.slurm`
  and put `MIN_CONTEXT=49152` before the commands of step 4; use the same value for Verified.

## 3. Open the tunnel (Mac, separate terminal, leave it open)
    ssh -N -L 8201:<node>:8201 <user>@usi.ch@bre.usi.ch
Check from another terminal; it must show `"max_model_len":65536`:

    curl -s localhost:8201/v1/models

## 4. Test, then full run (Mac)
    cd ~/USI/NCA/nca-project/local
    ./run_qwen_64k.sh test              # 2 tasks that failed with 32k
    cat runs/qwen_nca_64k_test/exit_statuses_*.yaml
    caffeinate -i ./run_qwen_64k.sh full
The job lasts 3h50. When it ends: `sbatch` again, reopen the tunnel to the new node, and repeat the `full` command. Finished tasks are
skipped; tasks that were interrupted are repeated.

## 5. Evaluate (Mac, VPN **off**)
Not before: with the VPN on, Docker cannot rebuild the images and the harness deletes them.
