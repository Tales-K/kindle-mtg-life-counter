#!/bin/sh
# Vigia de fora do KOReader (iniciado por ui/blackbox.lua, um por processo do KOReader).
# A cada 10 s olha o batimento que o app escreve em BEAT (a cada 5 s). Se o batimento parou ha mais
# de 25 s em duas olhadas seguidas E o processo do KOReader continuou gastando processador (nao
# esta so dormindo), grava no registro o estado do processo visto pelo sistema: estado, onde o
# kernel diz que ele esta (wchan/stack), memoria, threads e o top. Repete no maximo a cada 2 min.
# Sai sozinho quando o processo do KOReader termina.
P=$1
BEAT=$2
LOG=$3
[ -n "$P" ] && [ -n "$BEAT" ] && [ -n "$LOG" ] || exit 1

ticks() {
    # utime + stime (campos 14 e 15 de /proc/PID/stat; o nome entre parenteses pode ter espacos)
    set -- $(sed 's/^.*) //' "/proc/$P/stat" 2>/dev/null)
    echo $(( ${12:-0} + ${13:-0} ))
}

stale=0
reported=0
last=$(ticks)
while kill -0 "$P" 2>/dev/null; do
    sleep 10
    now=$(date +%s)
    beat=$(cat "$BEAT" 2>/dev/null)
    beat=${beat%%.*}
    case "$beat" in ''|*[!0-9]*) beat=$now ;; esac
    t=$(ticks)
    used=$((t - last))
    last=$t
    # mais de 3 s de processador nos ultimos 10 s (relogio do kernel a 100 por segundo)
    if [ $((now - beat)) -gt 25 ] && [ "$used" -gt 300 ]; then
        stale=$((stale + 1))
    else
        stale=0
    fi
    if [ "$stale" -ge 2 ] && [ $((now - reported)) -ge 120 ]; then
        reported=$now
        {
            echo "$(date '+%m-%d %H:%M:%S') WATCHDOG (outside KOReader): main loop silent for $((now - beat))s while using CPU ($used ticks in 10s)"
            echo "    state: $(sed 's/^.*) //' /proc/$P/stat | cut -d' ' -f1) wchan=$(cat /proc/$P/wchan 2>/dev/null)"
            grep -E '^(VmRSS|VmSize|Threads)' "/proc/$P/status" 2>/dev/null | sed 's/^/    /'
            sed 's/^/    kstack /' "/proc/$P/stack" 2>/dev/null
            for d in /proc/$P/task/*; do
                echo "    task ${d##*/} $(sed 's/^.*) //' "$d/stat" 2>/dev/null | cut -d' ' -f1) wchan=$(cat "$d/wchan" 2>/dev/null)"
            done
            top -b -n 1 2>/dev/null | head -12 | sed 's/^/    top /'
        } >> "$LOG" 2>&1
        sync
    fi
done
