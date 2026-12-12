# PDF mit den Qualifikationszeiten eines Events (pro Kategorie gereiht nach ATSX-Regel 305).
# Reines Prawn, damit auf dem Server kein Browser nötig ist.
class QualificationSheet
  ROWS_PER_PAGE = 32
  MM = 72 / 25.4
  INK = "0B0B0C"
  RED = "D6202B"
  MUTED = "44535F"
  STRIPE = "F2F7FA"
  LINE = "DBE6EE"
  FAINT = "9FB3C2"
  MARGIN = 14 * MM
  COLUMNS = [ [ :rank, 14 ], [ :rider, 72 ], [ :nation, 19 ], [ :run1, 19.25 ], [ :run2, 19.25 ], [ :best, 19.25 ], [ :gap, 19.25 ] ].freeze
  RULEBOOK = "ATSX Ice Cross Competitors’ Rulebook 2025–2026"

  Row = Struct.new(:rank, :last, :first, :nation, :times, :best, :gap)

  def initialize(event)
    @event = event
  end

  def filename = "#{@event.name.parameterize}-qualification.pdf"

  def render
    pdf = Prawn::Document.new(page_size: "A4", margin: 0, info: { Title: "#{@event.name} – Qualification times", Creator: "Ice Cross Austria Hub" })
    fonts = Rails.root.join("app/assets/fonts")
    pdf.font_families.update(
      "Bebas" => { normal: fonts.join("BebasNeue-Regular.ttf").to_s },
      "Noto" => { normal: fonts.join("NotoSans-Regular.ttf").to_s, bold: fonts.join("NotoSans-Bold.ttf").to_s }
    )
    pages = build_pages
    pages.each_with_index do |page, i|
      pdf.start_new_page if i.positive?
      draw_page(pdf, page)
    end
    pdf.render
  end

  # Seiten: je Kategorie in Blöcken zu 32 Zeilen. Fahrer ohne gültige Zeit entfallen.
  def build_pages
    @event.categories.includes(registrations: :rider).flat_map do |category|
      rows = rows_for(category)
      next [] if rows.empty?
      chunks = rows.each_slice(ROWS_PER_PAGE).to_a
      chunks.each_with_index.map { |chunk, i| { category: category.name, part: (i + 1 if chunks.size > 1), total: chunks.size, rows: chunk } }
    end
  end

  def rows_for(category)
    entries = category.registrations.select(&:trial_sort_key).sort_by { |r| [ r.trial_sort_key, r.rider.lastname.to_s.downcase, r.rider.firstname.to_s.downcase ] }
    leader = entries.first&.valid_times&.first
    rank = prev = nil
    entries.each_with_index.map do |r, i|
      key = r.trial_sort_key
      rank, prev = i + 1, key unless key == prev
      best = r.valid_times.first
      Row.new(rank, r.rider.lastname.to_s.strip, r.rider.firstname.to_s.strip, r.rider.nation.to_s,
              Array(r.qualification_times), best, (best - leader if best > leader))
    end
  end

  # "m:ss.cc" bzw. "s.cc" aus Millisekunden (abgeschnitten wie im Zeitnehmungssystem).
  def self.format_time(ms)
    cs = ms / 10
    m, s = cs.divmod(6000)
    s, c = s.divmod(100)
    m.positive? ? format("%d:%02d.%02d", m, s, c) : format("%d.%02d", s, c)
  end

  private
    def draw_page(pdf, page)
      draw_header(pdf, page)
      draw_table(pdf, page[:rows])
      draw_footer(pdf)
    end

    def draw_header(pdf, page)
      h = 38 * MM
      top = pdf.bounds.top
      pdf.fill_color INK
      pdf.fill_rectangle [ 0, top ], pdf.bounds.width, h
      pdf.fill_color RED
      pdf.fill_rectangle [ 0, top - h ], pdf.bounds.width, 1.8 * MM
      logo_w = 58 * MM
      pdf.image asset("landing/logo-white.png"), at: [ MARGIN, top - (h - 16.7 * MM) / 2 ], width: logo_w
      right = pdf.bounds.width - MARGIN
      subtitle = "#{@event.name} · Qualification#{" · #{page[:part]}/#{page[:total]}" if page[:part]}"
      pdf.fill_color "FFFFFF"
      pdf.font("Bebas") do
        pdf.character_spacing(1) { pdf.text_box subtitle, at: [ right - 420, top - 7 * MM ], width: 420, align: :right, size: 23 }
        pdf.text_box page[:category], at: [ right - 420, top - 7 * MM - 24 ], width: 420, align: :right, size: 52
      end
    end

    def draw_table(pdf, rows)
      y = pdf.bounds.top - 38 * MM - 1.8 * MM - 6 * MM
      x0 = MARGIN
      widths = COLUMNS.map { |_, w| w * MM }
      head_h = 9 * MM
      pdf.fill_color INK
      pdf.fill_rectangle [ x0, y ], widths.sum, head_h
      labels = { rank: "Rank", rider: "Rider", nation: "Nation", run1: "Run 1", run2: "Run 2", best: "Best", gap: "Gap" }
      pdf.fill_color "FFFFFF"
      pdf.font("Bebas") do
        pdf.character_spacing(1.2) do
          cells(widths, x0).each_with_index do |(cx, cw), i|
            key = COLUMNS[i].first
            pdf.text_box labels[key], at: [ cx + (key == :rank ? 0 : 2 * MM), y - 2.4 * MM ], width: (key == :rank ? cw : cw - 4 * MM), size: 16, align: align_for(key), overflow: :shrink_to_fit
          end
        end
      end
      y -= head_h
      row_h = 6.4 * MM
      rows.each_with_index do |row, i|
        if i.odd?
          pdf.fill_color STRIPE
          pdf.fill_rectangle [ x0, y ], widths.sum, row_h
        end
        pdf.stroke_color LINE
        pdf.line_width 0.57
        pdf.stroke_line [ x0, y - row_h ], [ x0 + widths.sum, y - row_h ]
        draw_row(pdf, row, cells(widths, x0), y, row_h)
        y -= row_h
      end
    end

    def draw_row(pdf, row, cols, y, row_h)
      ty = y - (row_h - 12) / 2 + 2
      values = {
        rank: [ row.rank.to_s, :bold, INK ],
        nation: [ row.nation, :normal, MUTED ],
        run1: [ time_cell(row.times[0]), :normal, INK ],
        run2: [ time_cell(row.times[1]), :normal, INK ],
        best: [ self.class.format_time(row.best), :bold, INK ],
        gap: [ (row.gap ? "+#{self.class.format_time(row.gap)}" : ""), :normal, MUTED ]
      }
      cols.each_with_index do |(cx, cw), i|
        key = COLUMNS[i].first
        if key == :rider
          draw_name(pdf, row, cx + 2 * MM, ty)
        else
          text, style, color = values[key]
          color = FAINT if text == "–"
          pdf.fill_color color
          pdf.font("Noto", style: style) { pdf.text_box text, at: [ cx + 2 * MM, ty ], width: cw - 4 * MM, size: 12, align: align_for(key), overflow: :shrink_to_fit }
        end
      end
    end

    def draw_name(pdf, row, x, y)
      last = row.last.upcase
      pdf.fill_color INK
      pdf.font("Noto", style: :bold) do
        pdf.text_box last, at: [ x, y ], size: 12, width: 200, overflow: :shrink_to_fit
        w = pdf.width_of(last, size: 12) + 4
        pdf.font("Noto") { pdf.text_box row.first, at: [ x + w, y ], size: 12, width: 200 }
      end
    end

    def draw_footer(pdf)
      base = 6 * MM
      line_y = base + 17 * MM + 3 * MM
      pdf.stroke_color INK
      pdf.line_width 0.85
      pdf.stroke_line [ MARGIN, line_y ], [ pdf.bounds.width - MARGIN, line_y ]
      logo_h = 17 * MM
      pdf.image asset("atsx-world-cup.png"), at: [ MARGIN, base + logo_h ], height: logo_h
      tx = MARGIN + logo_h + 4 * MM + 2
      pdf.fill_color INK
      pdf.font("Noto", style: :bold) { pdf.text_box "Held in accordance with the\n#{RULEBOOK}.", at: [ tx, base + logo_h - 2 ], size: 9, leading: 2.5, width: 300 }
      pdf.fill_color MUTED
      pdf.font("Noto") { pdf.text_box "Rule 305: fastest of two runs counts, ties by total time.\nTimes in seconds. – = no time recorded.", at: [ tx, base + logo_h - 2 - 2 * 11.5 - 2 ], size: 9, leading: 2.5, width: 300 }
      draw_site_link(pdf, base)
    end

    def draw_site_link(pdf, base)
      right = pdf.bounds.width - MARGIN
      fw, fh = 15 * MM, 10 * MM
      fy = base + 17 * MM / 2 + fh / 2
      pdf.fill_color RED
      pdf.fill_rectangle [ right - fw, fy ], fw, fh / 3
      pdf.fill_rectangle [ right - fw, fy - 2 * fh / 3 ], fw, fh / 3
      pdf.fill_color "FFFFFF"
      pdf.fill_rectangle [ right - fw, fy - fh / 3 ], fw, fh / 3
      pdf.font("Bebas") do
        size = 32
        main = "ICE-CROSS"
        w_main = pdf.width_of(main, size: size)
        w_at = pdf.width_of(".AT", size: size)
        x = right - fw - 4 * MM - w_main - w_at
        ty = fy - (fh - size * 0.7) / 2 + 1
        pdf.fill_color INK
        pdf.text_box main, at: [ x, ty ], size: size, width: w_main + 5
        pdf.fill_color RED
        pdf.text_box ".AT", at: [ x + w_main, ty ], size: size, width: w_at + 5
        pdf.link_annotation [ x, fy - fh, right, fy ], Border: [ 0, 0, 0 ], A: { Type: :Action, S: :URI, URI: PDF::Core::LiteralString.new("https://ice-cross.at") }
      end
    end

    def cells(widths, x0)
      xs = widths.each_with_object([ x0 ]) { |w, a| a << a.last + w }
      widths.each_with_index.map { |w, i| [ xs[i], w ] }
    end

    def align_for(key) = { rank: :center, rider: :left, nation: :left }.fetch(key, :right)

    def time_cell(ms)
      ms && ms.positive? && !Registration::TIME_CODES.key?(ms) ? self.class.format_time(ms) : "–"
    end


    def asset(path) = Rails.root.join("app/assets/images", path).to_s
end
