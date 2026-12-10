require_relative 'po'

module Schedule
  class Laminate
    def initialize(lines, panel_config)
      @lines = lines
      @panel_config = panel_config
    end

    def code
      return 'RAW' if raw
      @lines.find { |h| h[:sequence_num] == line_num }[:com_part_num]
    end

    def size
      return 0 if raw
      getsize(code)
    end

    # A date typed into a bin field: MMDDYY, sometimes with a suffix (081722-04).
    DATE_IN_BIN = /\A(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])\d\d(-\w+)?\z/

    def bin
      return '' if nobin
      row = @lines.find { |h| h[:sequence_num] == line_num }
      bins = [row[:prod_bin], row[:prod_detail]].map { |b| b.to_s.strip }
                                                .reject { |b| b.empty? || b == '--' || b =~ DATE_IN_BIN }
      bins.empty? ? '--' : bins.uniq.join(' ')
    end

    def qty_on_hand
      @lines.find { |h| h[:sequence_num] == line_num }[:prod_qty_on_hand]
    end

    def po
      Schedule::Po.new(wonum, code, prodcat)  # material_code will be passed in here
    end

    def prodstattype
      @lines.find { |h| h[:sequence_num] == line_num }[:prod_stattype]
    end

    def prodcat
      return '' if raw
      @lines.find { |h| h[:sequence_num] == line_num }[:product_category]
    end

    def desc1
      @lines.find { |h| h[:sequence_num] == line_num }[:prod_desc1].gsub(/[^\w ]/, '')
    end

    def desc2
      @lines.find { |h| h[:sequence_num] == line_num }[:prod_desc2].gsub(/[^\w ]/, '')
    end

    def weight
      @lines.find { |h| h[:sequence_num] == line_num }[:weight].to_i
    end

    def instructions
      get_lam_instructions
    end

    private

    def line_num
      @panel_config.core_last_line + (@panel_config.facedown || @panel_config.g2s ? 1 : 2)
    end

    def wonum
      if @lines[0][:wo_num] > 0
        @lines[0][:wo_num]
      elsif @lines[0][:wt_num] > 0
        @lines[0][:wt_num]
      else
        0
      end
    end

    def getsize(code)
    end

    def get_lam_instructions
      text = ''
      text << " NOT F2F!! " if code.start_with?("8213K28")
      text << " USE MG, NOT FR!! " if code.start_with?("W465CA")
      text << " *RAW 1 SIDE*" if raw
      text << " *USE BLACK BACKER!!* " if code.start_with?("BACKER0292")
      return text
    end
  end

  class Face < Laminate
    private

    def line_num
      @panel_config.core_last_line + (@panel_config.facedown ? 1 : 2)
    end

    def raw
      @panel_config.rawface
    end
    
    alias_method :nobin, :raw
  end

  class Back < Laminate
    private

    def line_num
      @panel_config.core_last_line + (@panel_config.facedown ? 2 : 1)
    end

    def raw
      @panel_config.rawback
    end
    
    alias_method :nobin, :raw
  end
end

