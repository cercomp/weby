module Weby
  module DiffHighlighter
    BACKWARD_BOUNDARY = /[\s\/"'<>=]/
    FORWARD_BOUNDARY = /[\s"'<>]/
    DEFAULT_SUMMARY_THRESHOLD = 80
    DEFAULT_MAX_SNIPPET = 180

    module_function

    # Computes the minimal changed span between two strings using common prefix/suffix,
    # snapped to nearby token/URL boundaries so changes remain readable without dumping
    # the entire HTML/text payload.
    def compute(before_val, after_val, context: 25, max_length: DEFAULT_MAX_SNIPPET, snap_window: 35)
      a = before_val.to_s
      b = after_val.to_s

      if a == b
        return {
          identical: true,
          prefix_context: '',
          changed_before: '',
          changed_after: '',
          suffix_context: '',
          truncated_before: false,
          truncated_after: false,
          before_total: a.length,
          after_total: b.length
        }
      end

      prefix_len = common_prefix_length(a, b)
      suffix_len = common_suffix_length(a, b, prefix_len)

      raw_a_end = a.length - suffix_len
      raw_b_end = b.length - suffix_len

      # Snap start backwards and end forwards to a nearby boundary for readable tokens
      snap_start = snap_backward(a, prefix_len, snap_window)
      a_end = snap_forward(a, raw_a_end, snap_window)
      b_end = snap_forward(b, raw_b_end, snap_window)

      # Keep suffix delta consistent if one side snapped further forward
      # (compute exact suffix offset from raw_a_end/raw_b_end)
      a_suffix_pad = a_end - raw_a_end
      b_suffix_pad = b_end - raw_b_end
      suffix_pad = [a_suffix_pad, b_suffix_pad].max
      a_end = [raw_a_end + suffix_pad, a.length].min
      b_end = [raw_b_end + suffix_pad, b.length].min

      changed_a = a[snap_start...a_end].to_s
      changed_b = b[snap_start...b_end].to_s

      ctx_start = [snap_start - context, 0].max
      prefix_context = context > 0 ? a[ctx_start...snap_start].to_s : ''
      suffix_context = context > 0 ? a[a_end, context].to_s : ''

      truncated_before = ctx_start > 0
      truncated_after = (a_end + suffix_context.length) < a.length || (b_end + suffix_context.length) < b.length

      {
        identical: false,
        prefix_context: prefix_context,
        changed_before: truncate_if_needed(changed_a, max_length),
        changed_after: truncate_if_needed(changed_b, max_length),
        suffix_context: suffix_context,
        truncated_before: truncated_before,
        truncated_after: truncated_after,
        before_total: a.length,
        after_total: b.length
      }
    end

    # Returns [before_display, after_display] suitable for inline list summaries.
    # For short values (both <= threshold), returns the original values untouched.
    def summary_pair(before_val, after_val, threshold: DEFAULT_SUMMARY_THRESHOLD, max_length: DEFAULT_MAX_SNIPPET)
      a = before_val.to_s
      b = after_val.to_s

      return [a, b] if a.length <= threshold && b.length <= threshold

      diff = compute(a, b, context: 0, max_length: max_length)
      return [truncate_if_needed(a, max_length), truncate_if_needed(b, max_length)] if diff[:identical]

      lead = diff[:truncated_before] ? '…' : ''
      trail = diff[:truncated_after] ? '…' : ''

      before_text = diff[:changed_before].empty? ? '' : "#{lead}#{diff[:changed_before]}#{trail}"
      after_text = diff[:changed_after].empty? ? '' : "#{lead}#{diff[:changed_after]}#{trail}"

      [before_text, after_text]
    end

    def common_prefix_length(a, b)
      max_len = [a.length, b.length].min
      i = 0
      i += 1 while i < max_len && a[i] == b[i]
      i
    end

    def common_suffix_length(a, b, prefix_len)
      max_len = [a.length, b.length].min - prefix_len
      i = 0
      i += 1 while i < max_len && a[a.length - 1 - i] == b[b.length - 1 - i]
      i
    end

    def snap_backward(str, pos, window)
      return 0 if pos <= 0

      limit = [pos - window, 0].max
      idx = pos - 1
      while idx >= limit
        return idx + 1 if str[idx].match?(BACKWARD_BOUNDARY)
        idx -= 1
      end
      pos
    end

    def snap_forward(str, pos, window)
      return str.length if pos >= str.length

      limit = [pos + window, str.length].min
      idx = pos
      while idx < limit
        return idx if str[idx].match?(FORWARD_BOUNDARY)
        idx += 1
      end
      pos
    end

    def truncate_if_needed(str, max_length)
      return str if str.length <= max_length

      "#{str[0, max_length - 1]}…"
    end
  end
end
