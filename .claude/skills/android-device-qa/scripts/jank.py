import sys
rows=[l.split() for l in open(sys.argv[1]).read().strip().splitlines()]
period=int(rows[0][0]); fr=[int(r[1]) for r in rows[1:] if len(r)==3 and int(r[1])>0 and int(r[1])<2**62]
fr.sort()
iv=[(b-a)/1e6 for a,b in zip(fr,fr[1:])]
# only intervals inside active animation (gaps > 100ms = idle)
act=[x for x in iv if x<100]
p=period/1e6
jank=[x for x in act if x>p*1.5]
act_sorted=sorted(act)
pct=lambda q: act_sorted[int(len(act_sorted)*q)-1] if act_sorted else 0
print(f"period {p:.2f}ms frames {len(act)+1} janky(>1.5 vsync) {len(jank)} ({100*len(jank)/max(1,len(act)):.1f}%) p50 {pct(.5):.1f} p90 {pct(.9):.1f} p99 {pct(.99):.1f} max {max(act) if act else 0:.1f}")
