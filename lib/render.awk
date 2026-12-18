function paint_bar(val, max_val,    filled, i, bar, fill_ch, empty_ch) {
  filled = int((val * 20 / max_val) + 0.5)
  if (filled > 20) filled = 20
  if (filled < 0) filled = 0

  fill_ch = "█"
  empty_ch = "░"

  bar = "|"
  for (i = 1; i <= 20; i++) {
    if (i <= filled) bar = bar c_fill fill_ch rst
    else bar = bar c_track empty_ch rst
  }
  bar = bar "|"
  return bar
}

NR == 1 {
  if (mode == "prompts") {
    printf "%-3s %-8s %-32s %9s  %-22s  %7s  %-24s  %7s\n", "#", "time", "prompt", "+requests", "spike (20=max)", "cum.", "daily_est_reqs (~" cap ")", "total_M"
    printf "%-3s %-8s %-32s %9s  %-22s  %7s  %-24s  %7s\n", "---", "--------", "--------------------------------", "---------", "----------------------", "-------", "------------------------", "-------"
  } else {
    printf "%-10s %-34s %8s  %-26s  %5s  %7s  %10s\n", "day", "model", "requests", "daily_est_reqs (~" cap "/day)", "est%", "total_M", "uncached_K"
    printf "%-10s %-34s %8s  %-26s  %5s  %7s  %10s\n", "----------", "----------------------------------", "--------", "--------------------------", "-----", "-------", "----------"
  }
  next
}

{
  has_data = 1
  if (mode == "prompts") {
    b1 = paint_bar($4, 20)
    b2 = paint_bar($5, cap)
    printf "%-3s %-8s %-32s %+9d  %s  %7d  %-24s  %7s\n", $1, $2, $3, $4, b1, $5, b2, $6
  } else {
    model_name = (length($2) > 34) ? substr($2, 1, 33) "." : $2
    pct = int(($3 * 100 / cap) + 0.5)
    b1 = paint_bar($3, cap)
    printf "%-10s %-34s %8d  %-26s  %4d%%  %7s  %10s\n", $1, model_name, $3, b1, pct, $4, $5
  }
}

END {
  if (!has_data) {
    if (mode == "prompts") {
      print "No prompts on " TARGET_DAY "."
    } else {
      print "No OpenCode activity found."
    }
  }
}
