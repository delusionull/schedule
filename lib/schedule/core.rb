module Schedule
  class Core
    def initialize(lines, panel_config)
      @lines = lines
      @panel_config = panel_config
    end

    def codes
      return ['CUSTOMER CORE'] if @panel_config.customer_core &&
                                  @panel_config.core_last_line == 0
      c = get_codes(@lines, @panel_config)
      c.empty? ? ["No core. Check core codes."] : c
    end

    def bins
      @lines.find { |h| h[:sequence_num] == line_num }[:prod_bin]
    end

    def weight
      codes.sum{|code| wt(code)}
    end

    def instructions
      get_core_instructions
    end

    private

    def get_codes(lns, pconf)
      1.upto(pconf.core_last_line).collect do |line_num|
        lns.find { |h| h[:sequence_num] == line_num }[:com_part_num]
      end
    end

    def line_num
      @panel_config.core_last_line
    end

    def wt(code)
      @lines.find { |h| h[:com_part_num] == code }[:prod_weight].to_i
    end

    def get_core_instructions
      text = ''
      text << " cut down 5x12 and adjust" if @panel_config.cut5x12
      text << " *GLUE #{codes*' + '} CORES TOGETHER*" if codes.count > 1
      text << " *USE FR GLUE*" if @panel_config.frglue
      text << " *USE METAL GLUE*" if @panel_config.metalglue
      text << " cust core" if @panel_config.customer_core
      text << ' RUN 13 MIL ++' if @panel_config.europine
      return text
    end
  end
end

