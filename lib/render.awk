function strip_ansi(s,    result, i, c, bytes) {
    result = ""
    bytes = length(s)
    i = 1
    while (i <= bytes) {
        c = substr(s, i, 1)
        if (c == "\033" && i + 1 <= bytes && substr(s, i + 1, 1) == "[") {
            i += 2
            while (i <= bytes) {
                c = substr(s, i, 1)
                i++
                if (c ~ /^[A-Za-z]$/) break
            }
        } else {
            result = result c
            i++
        }
    }
    return result
}

function smart_truncate_model(model, w,    vendor, rest, suffix, prefix_len, suffix_len, middle) {
    if (wide == 1) return model
    if (dwidth(model) <= w) return model
    
    # Find vendor prefix (before first /)
    vendor = ""
    rest = model
    for (i = 1; i <= length(model); i++) {
        c = substr(model, i, 1)
        if (c == "/") {
            vendor = substr(model, 1, i)
            rest = substr(model, i + 1)
            break
        }
    }
    if (vendor == "") {
        # No vendor prefix, just truncate normally
        return trunc(model, w)
    }
    
    # Find variant suffix (after last : or last - that looks like a variant)
    suffix = ""
    suffix_start = 0
    for (i = length(rest); i >= 1; i--) {
        c = substr(rest, i, 1)
        if (c == ":" || (c == "-" && i > 1 && substr(rest, i-1, 1) ~ /[0-9]/)) {
            suffix = substr(rest, i)
            suffix_start = i
            break
        }
    }
    
    prefix_len = dwidth(vendor)
    suffix_len = dwidth(suffix)
    
    # If vendor + suffix fits, use them
    if (prefix_len + suffix_len + 1 <= w) {
        middle = substr(rest, 1, suffix_start - 1)
        available = w - prefix_len - suffix_len - 1
        if (dwidth(middle) > available) {
            middle = trunc(middle, available)
        }
        return vendor middle "…" suffix
    }
    
    # Otherwise just truncate vendor + …
    return trunc(model, w)
}

function dwidth(s,    i, c, w, bytes, byte) {
    s = strip_ansi(s)
    w = 0
    bytes = length(s)
    i = 1
    while (i <= bytes) {
        byte = substr(s, i, 1)
        if (byte ~ /^[\000-\177]$/) {
            w++
            i++
        } else if (byte ~ /^[\300-\337]$/) {
            if (i + 1 <= bytes) {
                c = substr(s, i + 1, 1)
                if (c ~ /^[\200-\277]$/) {
                    w += 2
                    i += 2
                } else {
                    w++
                    i++
                }
            } else {
                w++
                i++
            }
        } else if (byte ~ /^[\340-\357]$/) {
            if (i + 2 <= bytes) {
                c = substr(s, i + 1, 1)
                if (c ~ /^[\200-\277]$/) {
                    c = substr(s, i + 2, 1)
                    if (c ~ /^[\200-\277]$/) {
                        w += 2
                        i += 3
                    } else {
                        w++
                        i++
                    }
                } else {
                    w++
                    i++
                }
            } else {
                w++
                i++
            }
        } else if (byte ~ /^[\360-\367]$/) {
            if (i + 3 <= bytes) {
                c = substr(s, i + 1, 1)
                if (c ~ /^[\200-\277]$/) {
                    c = substr(s, i + 2, 1)
                    if (c ~ /^[\200-\277]$/) {
                        c = substr(s, i + 3, 1)
                        if (c ~ /^[\200-\277]$/) {
                            w += 2
                            i += 4
                        } else {
                            w++
                            i++
                        }
                    } else {
                        w++
                        i++
                    }
                } else {
                    w++
                    i++
                }
            } else {
                w++
                i++
            }
        } else {
            w++
            i++
        }
    }
    return w
}

function trunc(s, w,    result, dw, i, c, next_c, bytes) {
    dw = dwidth(s)
    if (dw <= w) return s
    result = ""
    bytes = length(s)
    i = 1
    while (i <= bytes && dwidth(result) < w - 1) {
        c = substr(s, i, 1)
        if (c ~ /^[\000-\177]$/) {
            result = result c
            i++
        } else if (c ~ /^[\300-\337]$/) {
            if (i + 1 <= bytes) {
                next_c = substr(s, i + 1, 1)
                if (next_c ~ /^[\200-\277]$/) {
                    if (dwidth(result) + 2 > w - 1) break
                    result = result c next_c
                    i += 2
                } else {
                    result = result c
                    i++
                }
            } else {
                result = result c
                i++
            }
        } else if (c ~ /^[\340-\357]$/) {
            if (i + 2 <= bytes) {
                next_c = substr(s, i + 1, 1)
                if (next_c ~ /^[\200-\277]$/) {
                    c = substr(s, i + 2, 1)
                    if (c ~ /^[\200-\277]$/) {
                        if (dwidth(result) + 2 > w - 1) break
                        result = result substr(s, i, 3)
                        i += 3
                    } else {
                        result = result substr(s, i, 1)
                        i++
                    }
                } else {
                    result = result substr(s, i, 1)
                    i++
                }
            } else {
                result = result substr(s, i, 1)
                i++
            }
        } else if (c ~ /^[\360-\367]$/) {
            if (i + 3 <= bytes) {
                next_c = substr(s, i + 1, 1)
                if (next_c ~ /^[\200-\277]$/) {
                    c = substr(s, i + 2, 1)
                    if (c ~ /^[\200-\277]$/) {
                        c = substr(s, i + 3, 1)
                        if (c ~ /^[\200-\277]$/) {
                            if (dwidth(result) + 2 > w - 1) break
                            result = result substr(s, i, 4)
                            i += 4
                        } else {
                            result = result substr(s, i, 1)
                            i++
                        }
                    } else {
                        result = result substr(s, i, 1)
                        i++
                    }
                } else {
                    result = result substr(s, i, 1)
                    i++
                }
            } else {
                result = result substr(s, i, 1)
                i++
            }
        } else {
            result = result c
            i++
        }
    }
    if (ascii == 1) return result "..."
    return result "…"
}

function pad(s, w,    dw, i) {
    dw = dwidth(s)
    if (dw >= w) return s
    for (i = 0; i < w - dw; i++) s = s " "
    return s
}

function paint_bar(val, max_val,    filled, i, bar, fill_ch, empty_ch) {
    filled = int((val * 20 / max_val) + 0.5)
    if (filled > 20) filled = 20
    if (filled < 0) filled = 0

    if (ascii == 1) {
        fill_ch = "#"
        empty_ch = "."
    } else {
        fill_ch = "█"
        empty_ch = "░"
    }

    bar = "|"
    for (i = 1; i <= 20; i++) {
        if (i <= filled) bar = bar c_fill fill_ch rst
        else bar = bar c_track empty_ch rst
    }
    bar = bar "|"
    return bar
}

function paint_bar_plain(val, max_val,    filled, i, bar, fill_ch, empty_ch) {
    filled = int((val * 20 / max_val) + 0.5)
    if (filled > 20) filled = 20
    if (filled < 0) filled = 0

    if (ascii == 1) {
        fill_ch = "#"
        empty_ch = "."
    } else {
        fill_ch = "█"
        empty_ch = "░"
    }

    bar = "|"
    for (i = 1; i <= 20; i++) {
        if (i <= filled) bar = bar fill_ch
        else bar = bar empty_ch
    }
    bar = bar "|"
    return bar
}

BEGIN {
    if (width == "") width = 100
    if (width < 40) width = 40
    if (width > 300) width = 300

    # Layout thresholds
    FULL_WIDTH = 100
    COMPACT_WIDTH = 72

    # Determine layout mode
    if (width >= FULL_WIDTH) layout = "full"
    else if (width >= COMPACT_WIDTH) layout = "compact"
    else layout = "text"

    # Bar width is always 22 visible cells (| + 20 + |)
    BAR_W = 22
}

NR == 1 {
    if (mode == "prompts") {
        if (layout == "full") {
            # Full layout: all columns
            # # (3) + time (8) + prompt (32) + +req (9) + spike (22) + cum (7) + daily_est (24) + total_M (7) + separators
            prompt_w = 32
            spike_w = BAR_W
            daily_est_w = 24
            printf "%-3s %-8s %-*s %9s  %-*s  %7s  %-*s  %7s\n", "#", "time", prompt_w, "prompt", "+requests", spike_w, "spike (20=max)", "cum.", daily_est_w, "daily_est_reqs (~" cap ")", "total_M"
            printf "%-3s %-8s %-*s %9s  %-*s  %7s  %-*s  %7s\n", "---", "--------", prompt_w, "--------------------------------", "---------", spike_w, "----------------------", "-------", daily_est_w, "------------------------", "-------"
        } else if (layout == "compact") {
            # Compact: drop daily_est bar, keep spike bar
            prompt_w = width - 3 - 1 - 8 - 1 - 9 - 1 - BAR_W - 1 - 7 - 1 - 7 - 1
            if (prompt_w < 10) prompt_w = 10
            spike_w = BAR_W
            printf "%-3s %-8s %-*s %9s  %-*s  %7s  %7s\n", "#", "time", prompt_w, "prompt", "+requests", spike_w, "spike (20=max)", "cum.", "total_M"
            printf "%-3s %-8s %-*s %9s  %-*s  %7s  %7s\n", "---", "--------", prompt_w, "--------------------------------", "---------", spike_w, "----------------------", "-------", "-------"
        } else {
            # Text only: no bars
            prompt_w = width - 3 - 1 - 8 - 1 - 9 - 1 - 7 - 1 - 7 - 1
            if (prompt_w < 10) prompt_w = 10
            printf "%-3s %-8s %-*s %9s  %7s  %7s\n", "#", "time", prompt_w, "prompt", "+requests", "cum.", "total_M"
            printf "%-3s %-8s %-*s %9s  %7s  %7s\n", "---", "--------", prompt_w, "--------------------------------", "---------", "-------", "-------"
        }
    } else {
        # Daily view
        if (layout == "full") {
            # day (10) + model (dynamic 16-40) + requests (8) + bar (26) + est% (5) + total_M (7) + uncached_K (10)
            model_w = width - 10 - 1 - 8 - 1 - 26 - 1 - 5 - 1 - 7 - 1 - 10 - 1
            if (model_w > 40) model_w = 40
            if (model_w < 16) model_w = 16
            bar_w = 26
            printf "%-10s %-*s %8s  %-*s  %5s  %7s  %10s\n", "day", model_w, "model", "requests", bar_w, "daily_est_reqs (~" cap "/day)", "est%", "total_M", "uncached_K"
            printf "%-10s %-*s %8s  %-*s  %5s  %7s  %10s\n", "----------", model_w, "----------------------------------", "--------", bar_w, "--------------------------", "-----", "-------", "----------"
        } else if (layout == "compact") {
            # Compact: drop daily_est bar, keep model column dynamic
            model_w = width - 10 - 1 - 8 - 1 - 5 - 1 - 7 - 1 - 10 - 1
            if (model_w > 40) model_w = 40
            if (model_w < 16) model_w = 16
            printf "%-10s %-*s %8s  %5s  %7s  %10s\n", "day", model_w, "model", "requests", "est%", "total_M", "uncached_K"
            printf "%-10s %-*s %8s  %5s  %7s  %10s\n", "----------", model_w, "----------------------------------", "--------", "-----", "-------", "----------"
        } else {
            # Text only: no bars
            model_w = width - 10 - 1 - 8 - 1 - 5 - 1 - 7 - 1 - 10 - 1
            if (model_w > 40) model_w = 40
            if (model_w < 10) model_w = 10
            printf "%-10s %-*s %8s  %5s  %7s  %10s\n", "day", model_w, "model", "requests", "est%", "total_M", "uncached_K"
            printf "%-10s %-*s %8s  %5s  %7s  %10s\n", "----------", model_w, "----------------------------------", "--------", "-----", "-------", "----------"
        }
    }
    next
}

{
    has_data = 1
    if (mode == "prompts") {
        if (layout == "full") {
            prompt_w = 32
            spike_w = BAR_W
            daily_est_w = 24
            b1 = paint_bar($4, 20)
            b2 = paint_bar($5, cap)
            prompt = (length($3) == 0) ? "(no text)" : $3
            prompt = trunc(prompt, prompt_w)
            printf "%-3s %-8s %-*s %+9d  %s  %7d  %-*s  %7s\n", pad($1, 3), pad($2, 8), prompt_w, pad(prompt, prompt_w), $4, b1, $5, daily_est_w, pad(b2, daily_est_w), $6
        } else if (layout == "compact") {
            prompt_w = width - 3 - 1 - 8 - 1 - 9 - 1 - BAR_W - 1 - 7 - 1 - 7 - 1
            if (prompt_w < 10) prompt_w = 10
            spike_w = BAR_W
            b1 = paint_bar($4, 20)
            b2 = paint_bar_plain($5, cap)
            prompt = (length($3) == 0) ? "(no text)" : $3
            prompt = trunc(prompt, prompt_w)
            printf "%-3s %-8s %-*s %+9d  %s  %7d  %7s\n", pad($1, 3), pad($2, 8), prompt_w, pad(prompt, prompt_w), $4, b1, $5, $6
        } else {
            prompt_w = width - 3 - 1 - 8 - 1 - 9 - 1 - 7 - 1 - 7 - 1
            if (prompt_w < 10) prompt_w = 10
            prompt = (length($3) == 0) ? "(no text)" : $3
            prompt = trunc(prompt, prompt_w)
            printf "%-3s %-8s %-*s %+9d  %7d  %7s\n", pad($1, 3), pad($2, 8), prompt_w, pad(prompt, prompt_w), $4, $5, $6
        }
    } else {
        if (layout == "full") {
            model_w = width - 10 - 1 - 8 - 1 - 26 - 1 - 5 - 1 - 7 - 1 - 10 - 1
            if (model_w > 40) model_w = 40
            if (model_w < 16) model_w = 16
            bar_w = 26
            model_name = $2
            if (model_name == "") model_name = "(unknown)"
            model_name = smart_truncate_model(model_name, model_w)
            pct = int(($3 * 100 / cap) + 0.5)
            b1 = paint_bar($3, cap)
            day_col = pad($1, 10)
            model_col = pad(model_name, model_w)
            bar_col = pad(b1, bar_w)
            printf "%-10s %-*s %8d  %-*s  %4d%%  %7s  %10s\n", day_col, model_w, model_col, $3, bar_w, bar_col, pct, $4, $5
        } else if (layout == "compact") {
            model_w = width - 10 - 1 - 8 - 1 - 5 - 1 - 7 - 1 - 10 - 1
            if (model_w > 40) model_w = 40
            if (model_w < 16) model_w = 16
            model_name = $2
            if (model_name == "") model_name = "(unknown)"
            model_name = smart_truncate_model(model_name, model_w)
            pct = int(($3 * 100 / cap) + 0.5)
            day_col = pad($1, 10)
            model_col = pad(model_name, model_w)
            printf "%-10s %-*s %8d  %4d%%  %7s  %10s\n", day_col, model_w, model_col, $3, pct, $4, $5
        } else {
            model_w = width - 10 - 1 - 8 - 1 - 5 - 1 - 7 - 1 - 10 - 1
            if (model_w > 40) model_w = 40
            if (model_w < 10) model_w = 10
            model_name = $2
            if (model_name == "") model_name = "(unknown)"
            model_name = smart_truncate_model(model_name, model_w)
            pct = int(($3 * 100 / cap) + 0.5)
            day_col = pad($1, 10)
            model_col = pad(model_name, model_w)
            printf "%-10s %-*s %8d  %4d%%  %7s  %10s\n", day_col, model_w, model_col, $3, pct, $4, $5
        }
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