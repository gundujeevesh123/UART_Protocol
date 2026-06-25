-- ============================================================
-- PROJECT 2: UART in VHDL  -  SINGLE FILE for ModelSim
-- Contains everything: baud_gen, uart_rx, uart_tx, uart_top,
-- and the testbench (tb_uart). Compile this ONE file, then
-- simulate "tb_uart".
--
-- Frame: 1 start bit, 8 data bits (LSB first), 1 stop bit.
-- "Error handling" = framing-error flag if the stop bit isn't '1'.
-- The testbench loops tx back into rx, sends 0xA5, and checks it.
-- ============================================================

-- ----------------------------------------------------------------
-- 1) BAUD RATE GENERATOR : one 'tick' every DVSR clocks (16x baud)
-- ----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity baud_gen is
    generic ( DVSR : integer := 326 );
    port (
        clk   : in  std_logic;
        reset : in  std_logic;
        tick  : out std_logic
    );
end baud_gen;

architecture arch of baud_gen is
    signal r_reg  : unsigned(15 downto 0);
    signal r_next : unsigned(15 downto 0);
begin
    process(clk, reset)
    begin
        if reset = '1' then
            r_reg <= (others => '0');
        elsif rising_edge(clk) then
            r_reg <= r_next;
        end if;
    end process;

    r_next <= (others => '0') when r_reg = to_unsigned(DVSR-1, 16)
              else r_reg + 1;
    tick   <= '1' when r_reg = to_unsigned(DVSR-1, 16) else '0';
end arch;


-- ----------------------------------------------------------------
-- 2) UART RECEIVER : serial line -> byte
-- ----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
    generic (
        DBIT    : integer := 8;
        SB_TICK : integer := 16
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        rx           : in  std_logic;
        s_tick       : in  std_logic;
        rx_done_tick : out std_logic;
        dout         : out std_logic_vector(DBIT-1 downto 0);
        frame_err    : out std_logic
    );
end uart_rx;

architecture arch of uart_rx is
    type state_type is (idle, start, data, stop);
    signal state_reg, state_next : state_type;
    signal s_reg, s_next : unsigned(3 downto 0);
    signal n_reg, n_next : unsigned(2 downto 0);
    signal b_reg, b_next : std_logic_vector(DBIT-1 downto 0);
    signal fe_reg, fe_next : std_logic;
begin
    process(clk, reset)
    begin
        if reset = '1' then
            state_reg <= idle;
            s_reg     <= (others => '0');
            n_reg     <= (others => '0');
            b_reg     <= (others => '0');
            fe_reg    <= '0';
        elsif rising_edge(clk) then
            state_reg <= state_next;
            s_reg     <= s_next;
            n_reg     <= n_next;
            b_reg     <= b_next;
            fe_reg    <= fe_next;
        end if;
    end process;

    process(state_reg, s_reg, n_reg, b_reg, fe_reg, s_tick, rx)
    begin
        state_next   <= state_reg;
        s_next       <= s_reg;
        n_next       <= n_reg;
        b_next       <= b_reg;
        fe_next      <= fe_reg;
        rx_done_tick <= '0';

        case state_reg is
            when idle =>
                if rx = '0' then
                    state_next <= start;
                    s_next     <= (others => '0');
                    fe_next    <= '0';
                end if;
            when start =>
                if s_tick = '1' then
                    if s_reg = 7 then
                        state_next <= data;
                        s_next     <= (others => '0');
                        n_next     <= (others => '0');
                    else
                        s_next <= s_reg + 1;
                    end if;
                end if;
            when data =>
                if s_tick = '1' then
                    if s_reg = 15 then
                        s_next <= (others => '0');
                        b_next <= rx & b_reg(DBIT-1 downto 1);
                        if n_reg = (DBIT-1) then
                            state_next <= stop;
                        else
                            n_next <= n_reg + 1;
                        end if;
                    else
                        s_next <= s_reg + 1;
                    end if;
                end if;
            when stop =>
                if s_tick = '1' then
                    if s_reg = (SB_TICK-1) then
                        state_next   <= idle;
                        rx_done_tick <= '1';
                        if rx = '0' then
                            fe_next <= '1';
                        end if;
                    else
                        s_next <= s_reg + 1;
                    end if;
                end if;
        end case;
    end process;

    dout      <= b_reg;
    frame_err <= fe_reg;
end arch;


-- ----------------------------------------------------------------
-- 3) UART TRANSMITTER : byte -> serial line
-- ----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx is
    generic (
        DBIT    : integer := 8;
        SB_TICK : integer := 16
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        tx_start     : in  std_logic;
        s_tick       : in  std_logic;
        din          : in  std_logic_vector(DBIT-1 downto 0);
        tx_done_tick : out std_logic;
        tx           : out std_logic
    );
end uart_tx;

architecture arch of uart_tx is
    type state_type is (idle, start, data, stop);
    signal state_reg, state_next : state_type;
    signal s_reg, s_next : unsigned(3 downto 0);
    signal n_reg, n_next : unsigned(2 downto 0);
    signal b_reg, b_next : std_logic_vector(DBIT-1 downto 0);
    signal tx_reg, tx_next : std_logic;
begin
    process(clk, reset)
    begin
        if reset = '1' then
            state_reg <= idle;
            s_reg     <= (others => '0');
            n_reg     <= (others => '0');
            b_reg     <= (others => '0');
            tx_reg    <= '1';
        elsif rising_edge(clk) then
            state_reg <= state_next;
            s_reg     <= s_next;
            n_reg     <= n_next;
            b_reg     <= b_next;
            tx_reg    <= tx_next;
        end if;
    end process;

    process(state_reg, s_reg, n_reg, b_reg, tx_reg, s_tick, tx_start, din)
    begin
        state_next   <= state_reg;
        s_next       <= s_reg;
        n_next       <= n_reg;
        b_next       <= b_reg;
        tx_next      <= tx_reg;
        tx_done_tick <= '0';

        case state_reg is
            when idle =>
                tx_next <= '1';
                if tx_start = '1' then
                    state_next <= start;
                    s_next     <= (others => '0');
                    b_next     <= din;
                end if;
            when start =>
                tx_next <= '0';
                if s_tick = '1' then
                    if s_reg = 15 then
                        state_next <= data;
                        s_next     <= (others => '0');
                        n_next     <= (others => '0');
                    else
                        s_next <= s_reg + 1;
                    end if;
                end if;
            when data =>
                tx_next <= b_reg(0);
                if s_tick = '1' then
                    if s_reg = 15 then
                        s_next <= (others => '0');
                        b_next <= '0' & b_reg(DBIT-1 downto 1);
                        if n_reg = (DBIT-1) then
                            state_next <= stop;
                        else
                            n_next <= n_reg + 1;
                        end if;
                    else
                        s_next <= s_reg + 1;
                    end if;
                end if;
            when stop =>
                tx_next <= '1';
                if s_tick = '1' then
                    if s_reg = (SB_TICK-1) then
                        state_next   <= idle;
                        tx_done_tick <= '1';
                    else
                        s_next <= s_reg + 1;
                    end if;
                end if;
        end case;
    end process;

    tx <= tx_reg;
end arch;


-- ----------------------------------------------------------------
-- 4) TOP : connects baud_gen + uart_rx + uart_tx
-- ----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity uart_top is
    generic (
        DVSR    : integer := 326;
        DBIT    : integer := 8;
        SB_TICK : integer := 16
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        rx           : in  std_logic;
        tx_start     : in  std_logic;
        din          : in  std_logic_vector(7 downto 0);
        tx           : out std_logic;
        tx_done_tick : out std_logic;
        rx_done_tick : out std_logic;
        dout         : out std_logic_vector(7 downto 0);
        frame_err    : out std_logic
    );
end uart_top;

architecture arch of uart_top is
    signal tick : std_logic;
begin
    baud_unit : entity work.baud_gen
        generic map (DVSR => DVSR)
        port map (clk => clk, reset => reset, tick => tick);

    rx_unit : entity work.uart_rx
        generic map (DBIT => DBIT, SB_TICK => SB_TICK)
        port map (clk => clk, reset => reset, rx => rx, s_tick => tick,
                  rx_done_tick => rx_done_tick, dout => dout, frame_err => frame_err);

    tx_unit : entity work.uart_tx
        generic map (DBIT => DBIT, SB_TICK => SB_TICK)
        port map (clk => clk, reset => reset, tx_start => tx_start, s_tick => tick,
                  din => din, tx_done_tick => tx_done_tick, tx => tx);
end arch;


-- ----------------------------------------------------------------
-- 5) TESTBENCH : loopback self-test (sends 0xA5, checks it comes back)
--    Self-stopping: just type "run -all" and it ends on its own.
-- ----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart is
end tb_uart;

architecture sim of tb_uart is
    constant DVSR : integer := 4;        -- small = fast simulation

    signal clk      : std_logic := '0';
    signal reset    : std_logic := '0';
    signal rx, tx   : std_logic;
    signal tx_start : std_logic := '0';
    signal din      : std_logic_vector(7 downto 0) := (others => '0');
    signal dout     : std_logic_vector(7 downto 0);
    signal tx_done_tick, rx_done_tick, frame_err : std_logic;
    signal sim_done : boolean := false;
begin
    rx <= tx;   -- LOOPBACK: transmitter feeds the receiver

    dut : entity work.uart_top
        generic map (DVSR => DVSR, DBIT => 8, SB_TICK => 16)
        port map (
            clk => clk, reset => reset, rx => rx,
            tx_start => tx_start, din => din, tx => tx,
            tx_done_tick => tx_done_tick, rx_done_tick => rx_done_tick,
            dout => dout, frame_err => frame_err
        );

    -- clock generator that STOPS when sim_done becomes true
    clk_proc : process
    begin
        while not sim_done loop
            clk <= '0';
            wait for 10 ns;
            clk <= '1';
            wait for 10 ns;
        end loop;
        wait;
    end process;

    stim : process
    begin
        reset <= '1';
        wait for 100 ns;
        reset <= '0';
        wait for 100 ns;

        -- send one byte: 0xA5
        din      <= x"A5";
        tx_start <= '1';
        wait until rising_edge(clk);
        tx_start <= '0';

        -- wait for the receiver to finish, then check
        wait until rx_done_tick = '1';
        wait for 1 ns;

        assert dout = x"A5"
            report "FAIL: received the wrong byte!" severity error;
        assert frame_err = '0'
            report "FAIL: unexpected framing error!" severity error;

        report "PASS: byte 0xA5 sent and received correctly." severity note;

        wait for 200 ns;
        sim_done <= true;   -- stops the clock so the simulation ends
        wait;
    end process;
end sim;
