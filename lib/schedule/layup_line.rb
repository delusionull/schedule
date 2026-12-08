require_relative 'core'
require_relative 'laminate'
require_relative 'panel_config'

module Schedule
  class LayupLine
    def initialize(lines)
      @lines = lines
      @part_num = part_num
      @pn_info = pn_info || prompt_for_pn_info
      @panel_config = panel_config
    end

    def part_num
      @lines[0][:part_num]
    end

    def wo_num
      (@lines[0][:wo_num].to_s + @lines[0][:wo_suffix].to_s.rjust(2, "0")).to_i
    end

    def wt_num
      @lines[0][:wt_num].to_i
    end

    def qty
      @lines[0][:wo_line_qty].to_i
    end

    def line_num
      @lines[0][:ord_line_num]
    end

    def thick
      Schedule::Constants::THICK[@pn_info[:thick]][:decimal]
    end

    def size
      @pn_info[:size]
    end

    def core
      Core.new(@lines, @panel_config)
    end

    def face
      Face.new(@lines, @panel_config)
    end

    def back
      Back.new(@lines, @panel_config)
    end

    def weight
      @lines[0][:fg_weight].to_i
    end

    def desc1
      @lines[0][:fg_desc1].gsub(/[^\w ]/, '')
    end

    def desc2
      @lines[0][:fg_desc2].gsub(/[^\w ]/, '')
    end

    PN_LINE = /\A\s*PN\s*:\s*(.*)\z/i
    OLD_PN = /!~(.+?)( |$)/
    NOTE_LINE = /\A\s*NOTE\s*:\s*(.*)\z/i
    TEXT_FIELD_MAX = 255

    def customer_pn
      typed = note_lines.map { |l| PN_LINE.match(l).to_a[1].to_s.strip }.find { |t| !t.empty? }
      typed ||= note_lines.map { |l| OLD_PN.match(l).to_a[1].to_s }.find { |t| !t.empty? }
      access_text(typed.to_s)
    end

    def with_notes(instructions)
      notes = note_lines.map { |l| NOTE_LINE.match(l).to_a[1].to_s.strip }.reject(&:empty?)
      access_text([instructions, notes.join('; ')].reject(&:empty?).join(' '))
    end

    def attn_flag
      #pk315 ? pk315 : inspect
      [pk315, inspect_flg, fr_backer, black_backer].compact.uniq.join(' ')
    end

    def ln_instructions
      get_ln_instr
    end

    private

    # Every component row repeats the line's comments.
    def note_lines
      @note_lines ||= @lines.flat_map { |row| (1..16).map { |n| row[:"ord_line_note#{n}"].to_s.strip } }
                            .reject(&:empty?).uniq
    end

    # Short Text holds 255; the insert quotes values with '.
    def access_text(text)
      text[0, TEXT_FIELD_MAX].gsub("'", "''")
    end

    def panel_config
      PanelConfig.new(@lines, @pn_info)
    end

    def get_ln_instr
      text = ''
      text = " LOOK! ➔ *29 max stack count*" if @lines[0][:ship_to_name].start_with?("GRID")
      text = " if Dolphin Grey lam ➔ *USE METAL GLUE*" if @lines[0][:ship_to_name].start_with?("HARDWOODS SPECIALTY")
      text << " *USE 204 BACKER*" if @panel_config.backer204
      text << " *F2F*" if @panel_config.backer203
      text << " *F2F IF VG*" if @panel_config.resin
      return text
    end

    def inspect_flg
      "INSPECT" if @lines[0][:ship_to_name].upcase.start_with?("WURTH")
    end

    def pk315
      "PK315" if @lines[0][:com_part_num].upcase.end_with?("PK315")
    end

    def fr_backer
      "FR BAKR" if @lines[0][:com_part_num].upcase.start_with?("BACKER0264")
    end

    def black_backer
      com_pn = @lines[0][:com_part_num]
      #print com_pn
      "BLACK BAKR" if @lines[0][:com_part_num].upcase.start_with?("BACKER0292")
    end

    def pn_info
      #ap @part_num
      # why doesn't pn # W 60335PB1640848 work?
      # but pn # W60350PB173113841 does
      # changing this line:
      #(?<back>(#{Schedule::Constants::BACK_CODES*'|'}|.{4}.*)) # the two digit back code
      # to this:
      #(?<back>(#{Schedule::Constants::BACK_CODES*'|'}|.{3}.*)) # the two digit back code
      return afi_pn_info if @part_num[0..1] == '0-'
      return cust_pn_info if /CUST/.match(@part_num)
      /
      (?<vend>(#{Schedule::Constants::VEND.keys*'|'})?)        # optional lam vendor indicator
      (?<face>(#{Schedule::Constants::FACE_CODES*'|'}|.{3}.*)) # the face code
      (?<core>#{Schedule::Constants::CORE_CODES*'|'})          # the two digit core code
      (?<thick>[0-5]\d)                                        # the panel thickness
      (?<back>(#{Schedule::Constants::BACK_CODES*'|'}|.{4}.*)) # the back code
      (?<size>#{Schedule::Constants::SIZE.keys*'|'})           # the two digit size code
      (?<orientation>[UD]?)                                    # the panel orientation
      /x.match(@part_num)
    end

    def afi_pn_info
      thick = /0-[^-]*-[^-]*-([0-5]\d)/.match(@part_num)[1]
      afi_size = /0-[^-]*-[^-]*-[0-5]\d(#{Schedule::Constants::AFI_INFOR_SIZE.keys*'|'})/.match(@part_num)[1]
      size = Schedule::Constants::AFI_INFOR_SIZE[afi_size]
      back =
        if /SAME/.match(@part_num)
          'G2'
        elsif /203-/.match(@part_num)
          'BK'
        else
          ''
        end
      return {:thick => thick, :size => size, :back => back, :face => '', :core => '' }
    end

    def cust_pn_info
      info =
      /
      (?<vend>(#{Schedule::Constants::VEND.keys*'|'})?)        # the laminate vendor indicator
      (?<face>(#{Schedule::Constants::FACE_CODES*'|'}|.{3}.*)) # the face code
      (?<core>#{Schedule::Constants::CORE_CODES*'|'})          # the two digit core code
      (?<thick>([0-5]\d)?)                                     # the panel thickness
      (?<back>(#{Schedule::Constants::BACK_CODES*'|'}|.{4}.*)) # the two digit back code
      (?<size>#{Schedule::Constants::SIZE.keys*'|'})           # the two digit size code
      (?<orientation>[UD]?)                                    # the panel orientation
      /x.match(@part_num)
      thick = info[:thick] || '00'
      return {:thick => thick,
              :size => info[:size],
              :back => info[:back],
              :face => info[:face],
              :core => info[:core],
              :orientation => info[:orientation] }
    end

    def prompt_for_pn_info
      puts "Cannot parse info from non-typical part number: #{@part_num}"
      puts "Please manually input required data."
      puts Schedule::Constants::THICK.keys*', '
      thick = Utils.prompt "Enter panel thickness in mm: "
      puts Schedule::Constants::CORE_CODES*', '
      core = Utils.prompt "Enter panel core code: "
      puts Schedule::Constants::SIZE.keys*', '
      size = Utils.prompt "Enter panel size code: "
      return {:thick => thick,
              :size => size.to_s.upcase,
              :back => back.to_s.upcase,
              :face => face.to_s.upcase,
              :core => core.to_s.upcase}
    end
  end
end

