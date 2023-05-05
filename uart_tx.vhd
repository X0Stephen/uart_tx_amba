-------------------------------------------------------------------------------
-- Copyright (c) Elsys Group
--
-- Use of this source code through a simulator and/or a compiler tool
-- is illegal if not authorized through Elsys Group License agreement.
-------------------------------------------------------------------------------
-- File : uart_tx.vhd
-- Author : Stephen Neopane 
-- Email : 
-- Organization: Elsys Cachan
-- Created : 03 May 2023
-- Last update : 03 May 2023
-- Simulators : ModelSim SE 10.5c
-- Synthesizers: QModelSim SE 10.5c
-- Targets :
-- Dependency : None
-------------------------------------------------------------------------------
-- Description : Description of my package
-------------------------------------------------------------------------------
-- Version : 1
-- Date : 2023 3rd May 
-- Modifier : Stephen Neopane	
-- Modif. : 
-- Second Line of my modifications : 
-------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_tx is
    port (
        Clk     : in  std_logic;
        Rst     : in  std_logic;
        Wdata   : in  std_logic_vector(7 downto 0);
        Rdata   : out std_logic_vector(7 downto 0);
        Adress : in  std_logic_vector(15 downto 0);
        RW      : in  std_logic;
        Req     : in  std_logic;
        Ack     : out std_logic;
        Tx      : out std_logic;
        Done    : out std_logic;
        IRQ     : out std_logic
    );
end uart_tx;

architecture Behavioral of uart_tx is

    ------------------ Internal registers  ----------------------------

    signal reg_data : std_logic_vector(7 downto 0) := (others => '0');
    signal reg_ctrl : std_logic_vector(1 downto 0) := "00";
    type register_type is array (0 to 12) of std_logic_vector(7 downto 0); 
    signal registers : register_type;

    --signal IRQ : std_logic := '0';

    ------------------ Baudrate calculation ----------------------------

    constant BAUDRATE : integer := 115200;                               -- Formula for the baudrate counter (1/baudrate) = 1/115200,Divisor : ((1/16*b) / (1/f))
    constant DIVISOR : integer := integer(50_000_000 / (16 * BAUDRATE)); -- with b= baudrate, f= 50Mhz, & 16 because that is how many cuts whe want in our range (it can change)
   
    -------------- Counter for baudrate generation ----------------------    We need the counter to count until the Max Value of Divisor,however the divisor starts at 0 so the formula is 
                                                                         --  (f/(16*baudrate)) - 1 <=> equvalent of DIVISOR-1
    signal counter : integer range 0 to DIVISOR-1 := 0;                  --  Initialised to 0 
   
    
    ------------- State machine for UART operation ----------------------

    type state is (idle, start, data, parity, stop);
    signal current_state : state := idle;

    --                 Achitecture Behavioral                          -- 
begin
    
    ack <= '0'; -- ACK signal starting value
    
    ------------------------- Process AMBA -------------------------------

    AMBA : process(Clk, Rst, Req) is 
    begin
        if Rst = '0' then 
           Ack <= '0';
           Rdata <= (others => '0');
        else
            if rising_edge(Clk) then
                       if Req ='1' and RW = '1' then
                          registers(to_integer(unsigned(Adress))) <= Wdata;    -- Ecriture 
                          Ack <= '1';		
                    elsif Req ='1' and RW = '0' then
                          Rdata <= registers(to_integer(unsigned(Adress))) ;   -- Lecture
                          Ack <= '1';
                    elsif Req = '0' then                                       -- Pas de request
                          Ack <= '0';
                   end if;
            else 
                       if Req = '0' and RW ='0' then 
                          Ack <= '0';
                       end if;		
            end if;
        end if;  
    
      end process AMBA;

    
    ------------------------- TX signal generation -----------------------
    Tx_signal: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                tx <= '1';
                counter <= 0;
                current_state <= idle;
                reg_ctrl <= "00";
            else
                case current_state is
                    when idle =>
                        if reg_ctrl(0) = '1' then
                            tx <= '0';
                            counter <= 0;
                            current_state <= start;
                        else
                            tx <= '1';
                            current_state <= idle;
                        end if;

                    when start =>
                        if counter = DIVISOR-1 then
                            counter <= 0;
                            current_state <= data;
                        else
                            counter <= counter + 1;
                            current_state <= start;
                        end if;

                    when data =>
                        if counter = DIVISOR-1 then
                            counter <= 0;
                            if reg_data(0) = '1' then
                                tx <= '1';
                            else
                                tx <= '0';
                            end if;
                            reg_data <= std_logic_vector(unsigned(reg_data(6 downto 0)) srl 1);
                            current_state <= parity;
                        else
                            counter <= counter + 1;
                            current_state <= data;
                        end if;

                    when parity =>
                        if counter = DIVISOR-1 then
                            counter <= 0;
                            if reg_ctrl(1) = '1' then
                                tx <= '0';
                            else
                                tx <= '1';
                            end if;
                            current_state <= stop;
                        else
                            counter <= counter + 1;
                            current_state <= parity;
                        end if;

                    when stop =>
                        if counter = DIVISOR-1 then
                            counter <= 0;
                            tx <= '1';
                            current_state <= idle;
                            reg_ctrl <= "00";
                            done <= '1';
                            IRQ <= '1';
                        else
                            counter <= counter + 1;
                            current_state <= stop;
                            IRQ <= '0';
                        end if;
                end case;
            end if;
        end if;
    end process Tx_signal;
end Behavioral;
    -- Register
