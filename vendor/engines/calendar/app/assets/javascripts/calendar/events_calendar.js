(function () {
  'use strict';

  const MONTHS_PT = [
    'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
    'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'
  ];
  const MONTHS_SHORT_PT = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'
  ];
  const WEEKDAYS_PT = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];

  const MONTHS_EN = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  const MONTHS_SHORT_EN = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  const WEEKDAYS_EN = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  const ICONS = {
    clock: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><polyline points="12 7 12 12 15 14"/></svg>',
    pin: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z"/><circle cx="12" cy="10" r="3"/></svg>',
    calendarPlus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/><line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/><line x1="12" y1="14" x2="12" y2="18"/><line x1="10" y1="16" x2="14" y2="16"/></svg>',
    arrowRight: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="5" y1="12" x2="19" y2="12"/><polyline points="12 5 19 12 12 19"/></svg>',
    calendarEmpty: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/><line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/></svg>',
    share: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><line x1="8.59" y1="13.51" x2="15.42" y2="17.49"/><line x1="15.41" y1="6.51" x2="8.59" y2="10.49"/></svg>',
    close: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>'
  };

  function pad(n) {
    return n < 10 ? '0' + n : String(n);
  }

  function toIsoDate(date) {
    return date.getFullYear() + '-' + pad(date.getMonth() + 1) + '-' + pad(date.getDate());
  }

  function parseIsoDate(str) {
    if (!str || !/^\d{4}-\d{2}-\d{2}$/.test(str)) return null;
    const parts = str.split('-').map(Number);
    const d = new Date(parts[0], parts[1] - 1, parts[2]);
    if (d.getFullYear() !== parts[0] || d.getMonth() !== parts[1] - 1 || d.getDate() !== parts[2]) {
      return null;
    }
    return d;
  }

  function parseMonthParam(str) {
    if (!str || !/^\d{4}-\d{2}$/.test(str)) return null;
    const parts = str.split('-').map(Number);
    if (parts[1] < 1 || parts[1] > 12) return null;
    return { year: parts[0], month: parts[1] - 1 };
  }

  function escapeHtml(value) {
    return String(value || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function safeHref(url) {
    if (!url) return '#';
    const trimmed = String(url).trim();
    if (trimmed.startsWith('/') || trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
      return trimmed;
    }
    return '#';
  }

  function parseEventDate(value) {
    if (!value) return null;
    const d = new Date(value);
    return isNaN(d.getTime()) ? null : d;
  }

  function dayStart(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate(), 0, 0, 0, 0);
  }

  function formatTime(date) {
    return pad(date.getHours()) + ':' + pad(date.getMinutes());
  }

  function initCalendar(root) {
    if (!root || root.dataset.wecInitialized === 'true') return;
    root.dataset.wecInitialized = 'true';

    const endpoint = root.dataset.endpoint || '/calendar';
    const locale = (root.dataset.locale || 'pt-BR').toLowerCase();
    const isPt = locale.startsWith('pt');
    const months = isPt ? MONTHS_PT : MONTHS_EN;
    const monthsShort = isPt ? MONTHS_SHORT_PT : MONTHS_SHORT_EN;
    const weekdays = isPt ? WEEKDAYS_PT : WEEKDAYS_EN;

    let i18n = {};
    let kindLabels = {};
    let initial = {};
    try { i18n = JSON.parse(root.dataset.i18n || '{}'); } catch (e) {}
    try { kindLabels = JSON.parse(root.dataset.kindLabels || '{}'); } catch (e) {}
    try { initial = JSON.parse(root.dataset.initial || '{}'); } catch (e) {}

    const today = new Date();
    const todayIso = toIsoDate(today);

    const parsedMonth = parseMonthParam(initial.month);
    const parsedDay = parseIsoDate(initial.day);
    const parsedRangeStart = parseIsoDate(initial.start);
    const parsedRangeEnd = parseIsoDate(initial.end);

    let initRangeStart = parsedRangeStart ? toIsoDate(parsedRangeStart) : null;
    let initRangeEnd = parsedRangeEnd ? toIsoDate(parsedRangeEnd) : null;
    if (initRangeStart && initRangeEnd && initRangeEnd < initRangeStart) {
      const tmp = initRangeStart;
      initRangeStart = initRangeEnd;
      initRangeEnd = tmp;
    }

    const focusDate = parsedRangeStart || parsedDay;

    const state = {
      year: focusDate ? focusDate.getFullYear() : (parsedMonth ? parsedMonth.year : today.getFullYear()),
      month: focusDate ? focusDate.getMonth() : (parsedMonth ? parsedMonth.month : today.getMonth()),
      selectedDay: (!initRangeStart && parsedDay) ? toIsoDate(parsedDay) : null,
      rangeStart: initRangeStart,
      rangeEnd: initRangeEnd,
      rangeMode: Boolean(initRangeStart),
      view: initial.view === 'list' ? 'list' : 'calendar',
      search: initial.search || '',
      kind: initial.kind || '',
      tags: initial.tags || '',
      events: [],
      loading: false,
      error: false
    };

    const MAX_RANGE_DAYS = 93;
    const cache = new Map();
    let abortController = null;
    let searchTimer = null;

    // DOM refs
    const els = {
      periodCount: root.querySelector('[data-wec-period-count]'),
      viewBtns: root.querySelectorAll('[data-wec-view]'),
      prevBtn: root.querySelector('[data-wec-prev]'),
      nextBtn: root.querySelector('[data-wec-next]'),
      todayBtn: root.querySelector('[data-wec-today]'),
      monthSelect: root.querySelector('[data-wec-month-select]'),
      yearSelect: root.querySelector('[data-wec-year-select]'),
      searchInput: root.querySelector('[data-wec-search]'),
      kindSelect: root.querySelector('[data-wec-kind]'),
      rangeToggle: root.querySelector('[data-wec-range-toggle]'),
      rangeStartInput: root.querySelector('[data-wec-range-start]'),
      rangeEndInput: root.querySelector('[data-wec-range-end]'),
      rangeClearBtn: root.querySelector('[data-wec-range-clear]'),
      rangeHint: root.querySelector('[data-wec-range-hint]'),
      activeFilters: root.querySelector('[data-wec-active-filters]'),
      workspace: root.querySelector('[data-wec-workspace]'),
      weekdaysRow: root.querySelector('[data-wec-weekdays]'),
      grid: root.querySelector('[data-wec-grid]'),
      agendaTitle: root.querySelector('[data-wec-agenda-title]'),
      agendaScopeBtn: root.querySelector('[data-wec-agenda-scope]'),
      agendaBody: root.querySelector('[data-wec-agenda-body]')
    };

    function populateSelectors() {
      if (els.weekdaysRow) {
        els.weekdaysRow.innerHTML = weekdays
          .map(function (w) { return '<div class="wec-weekday">' + escapeHtml(w) + '</div>'; })
          .join('');
      }

      if (els.monthSelect) {
        els.monthSelect.innerHTML = months
          .map(function (m, idx) { return '<option value="' + idx + '">' + escapeHtml(m) + '</option>'; })
          .join('');
      }

      syncYearOptions();
    }

    function syncYearOptions() {
      if (!els.yearSelect) return;
      const minYear = Math.min(today.getFullYear() - 5, state.year - 2);
      const maxYear = Math.max(today.getFullYear() + 5, state.year + 2);
      let html = '';
      for (let y = minYear; y <= maxYear; y++) {
        html += '<option value="' + y + '">' + y + '</option>';
      }
      els.yearSelect.innerHTML = html;
      els.yearSelect.value = String(state.year);
    }

    function hasCompleteRange() {
      return Boolean(state.rangeStart && state.rangeEnd);
    }

    function formatShortIso(iso) {
      const d = parseIsoDate(iso);
      if (!d) return iso || '';
      return pad(d.getDate()) + '/' + pad(d.getMonth() + 1) + '/' + d.getFullYear();
    }

    function clampRangeEnd(startIso, endIso) {
      const s = parseIsoDate(startIso);
      const e = parseIsoDate(endIso);
      if (!s || !e) return endIso;
      const diffDays = Math.round((e.getTime() - s.getTime()) / 86400000);
      if (diffDays <= MAX_RANGE_DAYS) return endIso;
      const clamped = new Date(s);
      clamped.setDate(clamped.getDate() + MAX_RANGE_DAYS);
      return toIsoDate(clamped);
    }

    function syncControls() {
      if (els.monthSelect) els.monthSelect.value = String(state.month);
      if (els.yearSelect) {
        if (!els.yearSelect.querySelector('option[value="' + state.year + '"]')) {
          syncYearOptions();
        }
        els.yearSelect.value = String(state.year);
      }
      if (els.searchInput && els.searchInput.value !== state.search) {
        els.searchInput.value = state.search;
      }
      if (els.kindSelect && els.kindSelect.value !== state.kind) {
        els.kindSelect.value = state.kind;
      }
      if (els.rangeToggle) {
        els.rangeToggle.classList.toggle('is-active', state.rangeMode);
        els.rangeToggle.setAttribute('aria-pressed', state.rangeMode ? 'true' : 'false');
      }
      if (els.rangeStartInput && els.rangeStartInput.value !== (state.rangeStart || '')) {
        els.rangeStartInput.value = state.rangeStart || '';
      }
      if (els.rangeEndInput && els.rangeEndInput.value !== (state.rangeEnd || '')) {
        els.rangeEndInput.value = state.rangeEnd || '';
      }
      if (els.rangeClearBtn) {
        els.rangeClearBtn.hidden = !(state.rangeStart || state.rangeEnd);
      }
      if (els.rangeHint) {
        if (state.rangeMode && state.rangeStart && !state.rangeEnd) {
          els.rangeHint.hidden = false;
          els.rangeHint.textContent = i18n.range_pick_end || 'Clique na data final no calendário para fechar o intervalo.';
        } else if (state.rangeMode && !state.rangeStart) {
          els.rangeHint.hidden = false;
          els.rangeHint.textContent = i18n.range_pick_start || 'Clique na data inicial e depois na data final no calendário.';
        } else {
          els.rangeHint.hidden = true;
          els.rangeHint.textContent = '';
        }
      }
      els.viewBtns.forEach(function (btn) {
        const active = btn.dataset.wecView === state.view;
        btn.classList.toggle('is-active', active);
        btn.setAttribute('aria-pressed', active ? 'true' : 'false');
      });
      if (els.workspace) {
        els.workspace.classList.toggle('is-list-mode', state.view === 'list');
      }
      renderActiveFilters();
    }

    function syncUrl() {
      if (!window.history || !window.history.replaceState) return;
      const params = new URLSearchParams();
      params.set('month', state.year + '-' + pad(state.month + 1));
      if (hasCompleteRange()) {
        params.set('start', state.rangeStart);
        params.set('end', state.rangeEnd);
      } else if (state.selectedDay) {
        params.set('day', state.selectedDay);
      }
      if (state.view !== 'calendar') params.set('view', state.view);
      if (state.search) params.set('search', state.search);
      if (state.kind) params.set('kind', state.kind);
      if (state.tags) params.set('tags', state.tags);
      const nextUrl = window.location.pathname + '?' + params.toString();
      window.history.replaceState(null, '', nextUrl);
    }

    function getVisibleRange() {
      const firstOfMonth = new Date(state.year, state.month, 1);
      const lastOfMonth = new Date(state.year, state.month + 1, 0);

      const gridStart = new Date(firstOfMonth);
      gridStart.setDate(firstOfMonth.getDate() - firstOfMonth.getDay());

      const gridEnd = new Date(lastOfMonth);
      gridEnd.setDate(lastOfMonth.getDate() + (6 - lastOfMonth.getDay()));

      return {
        monthStart: firstOfMonth,
        monthEnd: lastOfMonth,
        gridStart: gridStart,
        gridEnd: gridEnd
      };
    }

    function getFetchBounds() {
      const range = getVisibleRange();
      if (!hasCompleteRange()) {
        return { start: range.gridStart, end: range.gridEnd };
      }

      const rStart = parseIsoDate(state.rangeStart);
      const rEnd = parseIsoDate(state.rangeEnd);
      const minStart = rStart < range.gridStart ? rStart : range.gridStart;
      const maxEnd = rEnd > range.gridEnd ? rEnd : range.gridEnd;
      const spanDays = Math.round((maxEnd.getTime() - minStart.getTime()) / 86400000);

      if (spanDays <= MAX_RANGE_DAYS) {
        return { start: minStart, end: maxEnd };
      }
      return { start: rStart, end: rEnd };
    }

    function buildCacheKey(bounds) {
      return [
        toIsoDate(bounds.start),
        toIsoDate(bounds.end),
        state.search,
        state.kind,
        state.tags
      ].join('|');
    }

    function fetchPeriodEvents() {
      const bounds = getFetchBounds();
      const cacheKey = buildCacheKey(bounds);

      if (cache.has(cacheKey)) {
        state.events = cache.get(cacheKey);
        state.loading = false;
        state.error = false;
        render();
        return;
      }

      if (abortController) {
        abortController.abort();
      }
      abortController = typeof AbortController !== 'undefined' ? new AbortController() : null;

      state.loading = true;
      state.error = false;
      render();

      const params = new URLSearchParams({
        start: toIsoDate(bounds.start),
        end: toIsoDate(bounds.end)
      });
      if (state.search) params.set('search', state.search);
      if (state.kind) params.set('kind', state.kind);
      if (state.tags) params.set('tags', state.tags);

      const fetchOptions = {
        headers: { 'Accept': 'application/json' },
        credentials: 'same-origin'
      };
      if (abortController) fetchOptions.signal = abortController.signal;

      fetch(endpoint + '?' + params.toString(), fetchOptions)
        .then(function (resp) {
          if (!resp.ok) throw new Error('HTTP ' + resp.status);
          return resp.json();
        })
        .then(function (data) {
          const normalized = Array.isArray(data) ? data.map(normalizeEvent).filter(Boolean) : [];
          cache.set(cacheKey, normalized);
          state.events = normalized;
          state.loading = false;
          state.error = false;
          render();
        })
        .catch(function (err) {
          if (err && err.name === 'AbortError') return;
          state.loading = false;
          state.error = true;
          render();
        });
    }

    function normalizeEvent(raw) {
      const start = parseEventDate(raw.start);
      if (!start) return null;
      const end = parseEventDate(raw.end);
      const startDay = dayStart(start);
      const endDay = end && end >= start ? dayStart(end) : startDay;

      return {
        id: raw.id,
        title: raw.title || '',
        start: start,
        end: end,
        startDay: startDay,
        endDay: endDay,
        url: safeHref(raw.url),
        place: raw.place || '',
        kind: raw.kind || '',
        categories: Array.isArray(raw.categories) ? raw.categories : [],
        summary: raw.summary || '',
        sameDate: raw.same_date !== false && toIsoDate(startDay) === toIsoDate(endDay),
        onlyBeginDate: raw.only_begin_date === true || !end,
        googleCalendarUrl: raw.google_calendar_url ? safeHref(raw.google_calendar_url) : ''
      };
    }

    function eventsForDay(isoDate) {
      const target = parseIsoDate(isoDate);
      if (!target) return [];
      const targetTime = target.getTime();
      return state.events.filter(function (ev) {
        return ev.startDay.getTime() <= targetTime && ev.endDay.getTime() >= targetTime;
      });
    }

    function eventsForRange(startIso, endIso) {
      const s = parseIsoDate(startIso);
      const e = parseIsoDate(endIso);
      if (!s || !e) return [];
      const sTime = s.getTime();
      const eTime = e.getTime();
      return state.events.filter(function (ev) {
        return ev.startDay.getTime() <= eTime && ev.endDay.getTime() >= sTime;
      });
    }

    function eventsForCurrentMonth() {
      const range = getVisibleRange();
      const mStart = dayStart(range.monthStart).getTime();
      const mEnd = dayStart(range.monthEnd).getTime();
      return state.events.filter(function (ev) {
        return ev.startDay.getTime() <= mEnd && ev.endDay.getTime() >= mStart;
      });
    }

    function formatEventTimeSpan(ev) {
      if (ev.sameDate) {
        if (ev.onlyBeginDate || !ev.end) {
          return (i18n.all_day_or_start || 'A partir de') + ' ' + formatTime(ev.start);
        }
        return formatTime(ev.start) + ' - ' + formatTime(ev.end);
      }
      const startLabel = pad(ev.start.getDate()) + '/' + pad(ev.start.getMonth() + 1) + ' ' + formatTime(ev.start);
      const endLabel = ev.end
        ? (pad(ev.end.getDate()) + '/' + pad(ev.end.getMonth() + 1) + ' ' + formatTime(ev.end))
        : '';
      return endLabel ? (startLabel + ' a ' + endLabel) : startLabel;
    }

    function formatCount(count) {
      const unit = count === 1 ? (i18n.event_singular || 'evento') : (i18n.event_plural || 'eventos');
      return count + ' ' + unit;
    }

    function renderActiveFilters() {
      if (!els.activeFilters) return;
      const chips = [];

      if (hasCompleteRange()) {
        chips.push({
          type: 'range',
          label: (i18n.range_filter || 'Intervalo') + ': ' + formatShortIso(state.rangeStart) + ' a ' + formatShortIso(state.rangeEnd)
        });
      }
      if (state.search) {
        chips.push({
          type: 'search',
          label: '"' + state.search + '"'
        });
      }
      if (state.kind) {
        chips.push({
          type: 'kind',
          label: kindLabels[state.kind] || state.kind
        });
      }
      if (state.tags) {
        chips.push({
          type: 'tags',
          label: (i18n.category_filter || 'Categoria') + ': ' + state.tags
        });
      }

      if (chips.length === 0) {
        els.activeFilters.hidden = true;
        els.activeFilters.innerHTML = '';
        return;
      }

      els.activeFilters.hidden = false;
      els.activeFilters.innerHTML = chips.map(function (c) {
        return '<span class="wec-filter-chip">' +
          '<span>' + escapeHtml(c.label) + '</span>' +
          '<button type="button" class="wec-filter-chip-remove" data-wec-remove-filter="' + c.type + '" aria-label="Remover filtro">' +
          ICONS.close + '</button></span>';
      }).join('') +
        '<button type="button" class="wec-clear-btn" data-wec-clear-all>' +
        escapeHtml(i18n.clear_filters || 'Limpar filtros') + '</button>';
    }

    function renderGrid() {
      if (!els.grid) return;
      const range = getVisibleRange();
      const cells = [];
      const cursor = new Date(range.gridStart);

      while (cursor <= range.gridEnd) {
        const iso = toIsoDate(cursor);
        const inMonth = cursor.getMonth() === state.month;
        const isToday = iso === todayIso;
        const isRangeStart = Boolean(state.rangeStart && iso === state.rangeStart);
        const isRangeEnd = Boolean(state.rangeEnd && iso === state.rangeEnd);
        const isInRange = hasCompleteRange() && iso >= state.rangeStart && iso <= state.rangeEnd;
        const isSelected = (!hasCompleteRange() && iso === state.selectedDay) || isRangeStart || isRangeEnd;
        const dayEvents = eventsForDay(iso);

        const classes = ['wec-day'];
        if (!inMonth) classes.push('is-outside');
        if (isToday) classes.push('is-today');
        if (isInRange) classes.push('is-in-range');
        if (isRangeStart) classes.push('is-range-start');
        if (isRangeEnd) classes.push('is-range-end');
        if (isSelected) classes.push('is-selected');

        const ariaLabel = cursor.getDate() + ' ' + months[cursor.getMonth()] + ', ' + formatCount(dayEvents.length);

        let pillsHtml = '';
        if (dayEvents.length > 0) {
          const visible = dayEvents.slice(0, 2);
          pillsHtml = '<div class="wec-day-events">' +
            visible.map(function (ev) {
              return '<span class="wec-day-pill" title="' + escapeHtml(ev.title) + '">' + escapeHtml(ev.title) + '</span>';
            }).join('') +
            (dayEvents.length > 2
              ? '<span class="wec-day-more">+' + (dayEvents.length - 2) + ' ' + escapeHtml(i18n.more_events || 'mais') + '</span>'
              : '') +
            '</div>';
        }

        let dotsHtml = '';
        if (dayEvents.length > 0) {
          const dotCount = Math.min(dayEvents.length, 3);
          let dots = '';
          for (let i = 0; i < dotCount; i++) {
            dots += '<span class="wec-day-dot"></span>';
          }
          dotsHtml = '<div class="wec-day-dots" aria-hidden="true">' + dots + '</div>';
        }

        cells.push(
          '<button type="button" class="' + classes.join(' ') + '" data-wec-day="' + iso + '" ' +
          'aria-label="' + escapeHtml(ariaLabel) + '" aria-pressed="' + (isSelected ? 'true' : 'false') + '">' +
          '<span class="wec-day-top"><span class="wec-day-number">' + cursor.getDate() + '</span></span>' +
          pillsHtml + dotsHtml +
          '</button>'
        );

        cursor.setDate(cursor.getDate() + 1);
      }

      els.grid.innerHTML = cells.join('');
    }

    function renderAgenda() {
      if (!els.agendaBody) return;

      const showRange = hasCompleteRange();
      const showDay = !showRange && state.view === 'calendar' && Boolean(state.selectedDay);
      const monthEvents = eventsForCurrentMonth();
      const list = showRange
        ? eventsForRange(state.rangeStart, state.rangeEnd)
        : (showDay ? eventsForDay(state.selectedDay) : monthEvents);

      if (els.periodCount) {
        if (showRange) {
          els.periodCount.textContent = formatShortIso(state.rangeStart) + ' a ' + formatShortIso(state.rangeEnd) + ' · ' + formatCount(list.length);
        } else {
          els.periodCount.textContent = months[state.month] + ' ' + state.year + ' · ' + formatCount(monthEvents.length);
        }
      }

      if (els.agendaTitle) {
        if (showRange) {
          els.agendaTitle.textContent = formatShortIso(state.rangeStart) + ' a ' + formatShortIso(state.rangeEnd) + ' (' + formatCount(list.length) + ')';
        } else if (showDay) {
          const d = parseIsoDate(state.selectedDay);
          els.agendaTitle.textContent = d
            ? (pad(d.getDate()) + ' de ' + months[d.getMonth()] + ' (' + formatCount(list.length) + ')')
            : state.selectedDay;
        } else {
          els.agendaTitle.textContent = months[state.month] + ' ' + state.year + ' (' + formatCount(list.length) + ')';
        }
      }

      if (els.agendaScopeBtn) {
        els.agendaScopeBtn.hidden = !(showDay || showRange);
      }

      if (state.loading) {
        els.agendaBody.innerHTML =
          '<div class="wec-skeleton-list" role="status" aria-label="' + escapeHtml(i18n.loading || 'Carregando...') + '">' +
          [1, 2, 3].map(function () {
            return '<div class="wec-skeleton-item">' +
              '<div class="wec-skeleton-box"></div>' +
              '<div class="wec-skeleton-lines">' +
              '<div class="wec-skeleton-line is-title"></div>' +
              '<div class="wec-skeleton-line"></div>' +
              '<div class="wec-skeleton-line is-short"></div>' +
              '</div></div>';
          }).join('') + '</div>';
        return;
      }

      if (state.error) {
        els.agendaBody.innerHTML =
          '<div class="wec-state">' +
          '<div class="wec-state-icon">' + ICONS.calendarEmpty + '</div>' +
          '<p class="wec-state-title">' + escapeHtml(i18n.error_loading || 'Erro ao carregar eventos.') + '</p>' +
          '<button type="button" class="wec-today-btn" data-wec-retry>' + escapeHtml(i18n.retry || 'Tentar novamente') + '</button>' +
          '</div>';
        return;
      }

      if (list.length === 0) {
        const emptyTitle = showDay
          ? (i18n.no_events_day || 'Nenhum evento neste dia')
          : (i18n.no_events_period || 'Nenhum evento neste período');
        const hasFilters = Boolean(state.search || state.kind || state.tags);
        els.agendaBody.innerHTML =
          '<div class="wec-state">' +
          '<div class="wec-state-icon">' + ICONS.calendarEmpty + '</div>' +
          '<p class="wec-state-title">' + escapeHtml(emptyTitle) + '</p>' +
          '<p class="wec-state-desc">' + escapeHtml(i18n.no_events_hint || '') + '</p>' +
          (showDay
            ? '<button type="button" class="wec-today-btn" data-wec-agenda-scope>' + escapeHtml(i18n.show_whole_month || 'Ver mês inteiro') + '</button>'
            : (hasFilters
              ? '<button type="button" class="wec-today-btn" data-wec-clear-all>' + escapeHtml(i18n.clear_filters || 'Limpar filtros') + '</button>'
              : '')) +
          '</div>';
        return;
      }

      els.agendaBody.innerHTML = '<ul class="wec-event-list">' + list.map(renderEventCard).join('') + '</ul>';
    }

    function renderEventCard(ev) {
      const badgeDay = pad(ev.start.getDate());
      const badgeMonth = monthsShort[ev.start.getMonth()];
      const timeLabel = formatEventTimeSpan(ev);
      const kindText = ev.kind ? (kindLabels[ev.kind] || ev.kind) : '';

      const tagsHtml = (kindText || ev.categories.length > 0)
        ? '<div class="wec-event-tags">' +
          (kindText ? '<span class="wec-tag is-kind">' + escapeHtml(kindText) + '</span>' : '') +
          ev.categories.map(function (cat) {
            return '<button type="button" class="wec-tag" data-wec-tag="' + escapeHtml(cat) + '">' + escapeHtml(cat) + '</button>';
          }).join('') +
          '</div>'
        : '';

      const gcalBtn = ev.googleCalendarUrl && ev.googleCalendarUrl !== '#'
        ? '<a class="wec-action-link" href="' + escapeHtml(ev.googleCalendarUrl) + '" target="_blank" rel="noopener noreferrer">' +
          ICONS.calendarPlus + '<span>' + escapeHtml(i18n.add_google_calendar || 'Google Calendar') + '</span></a>'
        : '';

      const fullEventUrl = ev.url && ev.url.startsWith('/') ? (window.location.origin + ev.url) : ev.url;
      const shareBtn = ev.url && ev.url !== '#'
        ? '<button type="button" class="wec-action-link" data-weby-share-trigger ' +
          'data-share-url="' + escapeHtml(fullEventUrl) + '" ' +
          'data-share-path="' + escapeHtml(ev.url) + '" ' +
          'data-share-title="' + escapeHtml(ev.title) + '" ' +
          'data-share-shorten-endpoint="/r/shorten">' +
          ICONS.share + '<span>' + escapeHtml(i18n.share || 'Compartilhar') + '</span></button>'
        : '';

      return '<li class="wec-event-item">' +
        '<div class="wec-event-date-badge" aria-hidden="true">' +
          '<span class="wec-event-date-day">' + badgeDay + '</span>' +
          '<span class="wec-event-date-month">' + escapeHtml(badgeMonth) + '</span>' +
        '</div>' +
        '<div class="wec-event-content">' +
          '<h3 class="wec-event-title"><a href="' + escapeHtml(ev.url) + '">' + escapeHtml(ev.title) + '</a></h3>' +
          '<div class="wec-event-meta">' +
            '<span class="wec-meta-row">' + ICONS.clock + '<span>' + escapeHtml(timeLabel) + '</span></span>' +
            (ev.place ? '<span class="wec-meta-row">' + ICONS.pin + '<span>' + escapeHtml(ev.place) + '</span></span>' : '') +
          '</div>' +
          (ev.summary ? '<p class="wec-event-summary">' + escapeHtml(ev.summary) + '</p>' : '') +
          tagsHtml +
          '<div class="wec-event-actions">' +
            '<a class="wec-action-link is-primary" href="' + escapeHtml(ev.url) + '">' +
              '<span>' + escapeHtml(i18n.view_details || 'Ver detalhes') + '</span>' + ICONS.arrowRight +
            '</a>' +
            gcalBtn +
            shareBtn +
          '</div>' +
        '</div>' +
      '</li>';
    }

    function render() {
      syncControls();
      renderGrid();
      renderAgenda();
    }

    function changeMonth(delta) {
      const next = new Date(state.year, state.month + delta, 1);
      state.year = next.getFullYear();
      state.month = next.getMonth();
      state.selectedDay = null;
      syncUrl();
      fetchPeriodEvents();
    }

    // Event bindings
    if (els.prevBtn) {
      els.prevBtn.addEventListener('click', function () { changeMonth(-1); });
    }
    if (els.nextBtn) {
      els.nextBtn.addEventListener('click', function () { changeMonth(1); });
    }
    if (els.todayBtn) {
      els.todayBtn.addEventListener('click', function () {
        state.year = today.getFullYear();
        state.month = today.getMonth();
        state.selectedDay = state.view === 'calendar' ? todayIso : null;
        syncUrl();
        fetchPeriodEvents();
      });
    }
    if (els.monthSelect) {
      els.monthSelect.addEventListener('change', function () {
        state.month = Number(els.monthSelect.value);
        state.selectedDay = null;
        syncUrl();
        fetchPeriodEvents();
      });
    }
    if (els.yearSelect) {
      els.yearSelect.addEventListener('change', function () {
        state.year = Number(els.yearSelect.value);
        state.selectedDay = null;
        syncUrl();
        fetchPeriodEvents();
      });
    }
    if (els.kindSelect) {
      els.kindSelect.addEventListener('change', function () {
        state.kind = els.kindSelect.value;
        syncUrl();
        fetchPeriodEvents();
      });
    }
    if (els.searchInput) {
      els.searchInput.addEventListener('input', function () {
        clearTimeout(searchTimer);
        searchTimer = setTimeout(function () {
          state.search = els.searchInput.value.trim();
          syncUrl();
          fetchPeriodEvents();
        }, 280);
      });
    }
    els.viewBtns.forEach(function (btn) {
      btn.addEventListener('click', function () {
        state.view = btn.dataset.wecView === 'list' ? 'list' : 'calendar';
        syncUrl();
        render();
      });
    });

    function applyRangeFromInputs() {
      let startVal = els.rangeStartInput ? els.rangeStartInput.value.trim() : '';
      let endVal = els.rangeEndInput ? els.rangeEndInput.value.trim() : '';

      if (!startVal && !endVal) {
        state.rangeStart = null;
        state.rangeEnd = null;
        syncUrl();
        fetchPeriodEvents();
        return;
      }

      if (startVal && !endVal) {
        endVal = startVal;
      } else if (!startVal && endVal) {
        startVal = endVal;
      }

      if (endVal < startVal) {
        const tmp = startVal;
        startVal = endVal;
        endVal = tmp;
      }

      endVal = clampRangeEnd(startVal, endVal);

      state.rangeStart = startVal;
      state.rangeEnd = endVal;
      state.rangeMode = true;
      state.selectedDay = null;

      const focus = parseIsoDate(startVal);
      if (focus) {
        state.year = focus.getFullYear();
        state.month = focus.getMonth();
      }

      syncUrl();
      fetchPeriodEvents();
    }

    if (els.rangeToggle) {
      els.rangeToggle.addEventListener('click', function () {
        state.rangeMode = !state.rangeMode;
        if (!state.rangeMode && (state.rangeStart || state.rangeEnd)) {
          state.rangeStart = null;
          state.rangeEnd = null;
          syncUrl();
          fetchPeriodEvents();
        } else {
          state.selectedDay = null;
          render();
        }
      });
    }
    if (els.rangeStartInput) {
      els.rangeStartInput.addEventListener('change', applyRangeFromInputs);
    }
    if (els.rangeEndInput) {
      els.rangeEndInput.addEventListener('change', applyRangeFromInputs);
    }
    if (els.rangeClearBtn) {
      els.rangeClearBtn.addEventListener('click', function () {
        state.rangeStart = null;
        state.rangeEnd = null;
        state.rangeMode = false;
        syncUrl();
        fetchPeriodEvents();
      });
    }

    root.addEventListener('click', function (ev) {
      const dayBtn = ev.target.closest('[data-wec-day]');
      if (dayBtn) {
        const clickedIso = dayBtn.dataset.wecDay;
        const clickedDate = parseIsoDate(clickedIso);

        if (state.rangeMode || (ev.shiftKey && state.selectedDay)) {
          if (!state.rangeMode && ev.shiftKey && state.selectedDay) {
            state.rangeMode = true;
            state.rangeStart = state.selectedDay;
            state.rangeEnd = null;
          }

          if (!state.rangeStart || (state.rangeStart && state.rangeEnd)) {
            state.rangeStart = clickedIso;
            state.rangeEnd = null;
            state.selectedDay = null;
            render();
          } else {
            let startIso = state.rangeStart;
            let endIso = clickedIso;
            if (endIso < startIso) {
              const tmp = startIso;
              startIso = endIso;
              endIso = tmp;
            }
            endIso = clampRangeEnd(startIso, endIso);
            state.rangeStart = startIso;
            state.rangeEnd = endIso;
            state.selectedDay = null;
            syncUrl();
            fetchPeriodEvents();
          }
          return;
        }

        state.rangeStart = null;
        state.rangeEnd = null;

        if (clickedDate && (clickedDate.getMonth() !== state.month || clickedDate.getFullYear() !== state.year)) {
          state.year = clickedDate.getFullYear();
          state.month = clickedDate.getMonth();
          state.selectedDay = clickedIso;
          syncUrl();
          fetchPeriodEvents();
        } else {
          state.selectedDay = state.selectedDay === clickedIso ? null : clickedIso;
          syncUrl();
          render();
        }
        return;
      }

      if (ev.target.closest('[data-wec-agenda-scope]')) {
        state.selectedDay = null;
        state.rangeStart = null;
        state.rangeEnd = null;
        state.rangeMode = false;
        syncUrl();
        fetchPeriodEvents();
        return;
      }

      const tagBtn = ev.target.closest('[data-wec-tag]');
      if (tagBtn) {
        state.tags = tagBtn.dataset.wecTag || '';
        syncUrl();
        fetchPeriodEvents();
        return;
      }

      const removeFilterBtn = ev.target.closest('[data-wec-remove-filter]');
      if (removeFilterBtn) {
        const type = removeFilterBtn.dataset.wecRemoveFilter;
        if (type === 'range') {
          state.rangeStart = null;
          state.rangeEnd = null;
          state.rangeMode = false;
        }
        if (type === 'search') state.search = '';
        if (type === 'kind') state.kind = '';
        if (type === 'tags') state.tags = '';
        syncUrl();
        fetchPeriodEvents();
        return;
      }

      if (ev.target.closest('[data-wec-clear-all]')) {
        state.rangeStart = null;
        state.rangeEnd = null;
        state.rangeMode = false;
        state.search = '';
        state.kind = '';
        state.tags = '';
        syncUrl();
        fetchPeriodEvents();
        return;
      }

      if (ev.target.closest('[data-wec-retry]')) {
        cache.clear();
        fetchPeriodEvents();
      }
    });

    populateSelectors();
    syncControls();
    fetchPeriodEvents();
  }

  function boot() {
    document.querySelectorAll('[data-weby-events-calendar]').forEach(initCalendar);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
