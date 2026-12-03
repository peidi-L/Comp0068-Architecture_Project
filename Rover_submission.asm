# assemble this file on its own in MARS with delayed branching off
# open Tools > Keyboard and Display MMIO Simulator and connect to MIPS before Run
# enter the starting settings in Run I/O
# enter rover commands in the MMIO tool's Keyboard area

# optional low battery mode instructions
# While the rover is online, type L n in the keyboard simulator and press Enter.
# Use a whole number from 1 to 100 for n.
# Low battery mode turns on when the charge is at or below n% of maximum capacity.
# Type L 100 to turn it on immediately. Leave it disabled by skipping the L command.

# optional automatic docking instructions
# While the rover is online, type A in the keyboard simulator and press Enter.
# Automatic docking starts when the charge falls below 10% of maximum capacity.
# Docking pauses the drain and adds 2 units per second for 5 seconds.
# Leave it disabled by skipping the A command.

# optional drilling and sample collection instructions
# While the rover is online, type X in the keyboard simulator and press Enter to drill one sample.
# Each drill uses 2 units of charge and the rover can store up to 5 samples.
# Drilling is not allowed in low battery mode.
# Type U and press Enter to upload the stored samples and empty the storage.

.data
heading_str: .asciiz "=== ROVER POWER CONTROLLER v1.0 ===\n"
welcome_str: .asciiz "\nRover online. Beginning telemetry.\n"
charge_str: .asciiz ", IBC = "
maxcharge_str: .asciiz ", MBC = "
drain_str: .asciiz "PDR = "

# messages asking for the starting values
drain_prompt_str: .asciiz "Enter power drain rate PDR (units/sec) [default 1]: "
maxcharge_prompt_str: .asciiz "Enter maximum battery capacity MBC [default 15]: "
charge_prompt_str: .asciiz "Enter initial battery charge IBC [default 5]: "

# messages for accepted settings and invalid input
config_str: .asciiz "\nConfiguration accepted. "
invalid_str: .asciiz "Invalid value. Enter a positive integer.\n"
range_str: .asciiz "IBC must not exceed MBC. Try again.\n"

#Marina contribution
zerobattery: .asciiz "Error, charge level equal to or less than 0. Rover is offline!\n"
offline: .word 0
offline_msg: .asciiz "Rover is offline. Perform a reset (R) to continue.\n"
traverse_str: .asciiz "Traverse executed: -"

#PTY part 8
reset_str: .asciiz "Systems reset. Rover back online.\n"

buffer: .space 64
# reserving 64 bytes in memory for the input string
# this includes space for the newline and the zero byte ending the string

# original rover levels
PDR: .word 1
# power drain rate
MBC: .word 15
# maximum battery capacity
IBC: .word 5
# initial battery charge
charge: .word 0
# this is given by IBC when the program starts

goodbye_str: .asciiz "Telemetry link closed. Mission session ended."

command_buffer: .space 64

# Stage 4: command interface
recharge_str:   .asciiz "Recharge accepted: +"
solar_str: .asciiz "Solar array aligned: +"
units_str:      .asciiz " units.\n"
invalid_command_str:    .asciiz "Invalid command. Use C n | S n | D n | T n | R | Q.\nn should be positive\n"
cap_str:        .asciiz "Error, maximum battery capacity reached! Capped to the Max.\n"

#step 6 Qixiong
dock_str: .asciiz "Docked at charging station: +"
#step 9 Qixiong
last_tick_ms: .word 0
elapsed_seconds: .word 0
time_prefix_str: .asciiz "[t="
colon_str: .asciiz ":"
telemetry_charge_str: .asciiz "] Charge: "
slash_str: .asciiz "/"
offline_suffix_str: .asciiz "  -- ROVER OFFLINE --"
newline_str: .asciiz "\n"
step9_prompt_str: .asciiz "Command (C n | S n | D n | T n | R | Q): "
line_open: .word 0
was_offline: .word 0

low_level: .word 0
# the percentage chosen by the user
# zero means the low battery feature has not been enabled

low_threshold: .word 0
# the battery charge level at which low battery mode activates

low_mode: .word 0
# zero means normal mode and one means low battery mode

half_carry: .word 0
# keeping track of half a unit when the drain rate is odd

sample_count: .word 0
# number of samples collected so far
sample_capacity: .word 5
# the most samples the rover can store
drill_cost: .word 2
# charge used by one drill
drill_re_str: .asciiz "Sample collected: "
drill_lb_str: .asciiz "Cannot drill in low battery mode.\n"
drill_fs_str: .asciiz "Sample storage is full.\n"
upload_str: .asciiz "Samples uploaded: "
upload_empty_str: .asciiz "No samples to upload.\n"

low_set_str: .asciiz "Low battery level set to "
low_set_mid_str: .asciiz "% of MBC ("
low_set_end_str: .asciiz " units).\n"
low_range_str: .asciiz "Low battery level must be between 1 and 100.\n"
low_on_str: .asciiz "Low battery mode ON.\n"
low_off_str: .asciiz "Low battery mode OFF.\n"
low_suffix_str: .asciiz " -- LOW POWER --"

# automatic docking (AD) variables and messages
AD_yes: .word 0
# 0 until the A command switches automatic docking on, then 1
AD_active: .word 0
# 1 while docking, 0 during normal operation
AD_time_start: .word 0
AD_elapsed: .word 0
# counts the 5 charging seconds
AD_charge_rate: .word 2
# adds 2 battery units per charging second
AD_on_str: .asciiz "Automatic Docking (AD) enabled.\n"
AD_already_str: .asciiz "Automatic Docking (AD) is already enabled.\n"
AD_lowIBC: .asciiz "\nInitial battery charge is below 10% of MBC.\nAutomatic Docking (AD) will not activate during this session.\n"
AD_hint: .asciiz "\nBattery charge is below 10% of MBC.\nAutomatic Docking (AD) activated.\nRover will stop moving and battery drain will pause for 5 seconds.\n"
AD_busy_str: .asciiz "\nRover is docking. Work is stopped. \n"
AD_complete_str: .asciiz "\nAutomatic Docking (AD) completed. \nRover operation resumed. \n"

.text
.globl main

main:
    # to print the heading
    addi $v0, $0, 4
    # adding number four to zero which is in register zero
    # placing it in register v0 which is another name for register 2
    # the register v0 is used by MARS to identify which service syscall should request
    # service number 4 means print string
    # note that service 4 specifically reads the string's address from register a0

    la $a0, heading_str
    # putting the address of the message string into register a0

    syscall
    # executing the MARS service four
    # printing the string whose address is in a0


    # to read the power drain rate
    la $a0, drain_prompt_str
    # putting the address of the prompt into a0
    li $a1, 1
    # putting the default value 1 into a1
    # these are the arguments that read_setting will use

    jal read_setting
    # jumping to read_setting and saving the return address in ra
    # when read_setting returns, v0 contains the selected number
    sw $v0, PDR
    # storing that number in memory at PDR before reading the next setting

    # to read the maximum battery capacity
    la $a0, maxcharge_prompt_str
    li $a1, 15
    # passing the prompt address and the default value 15
    jal read_setting
    sw $v0, MBC
    # storing the selected maximum capacity in memory

read_ibc:
    # to read the initial battery charge
    la $a0, charge_prompt_str
    li $a1, 5
    # passing the prompt address and the default value 5
    jal read_setting
    # v0 now contains the selected initial charge

    lw $t0, MBC
    # loading the accepted maximum capacity into t0
    bgt $v0, $t0, bad_ibc
    # jumping to bad_ibc if the initial charge is greater than the capacity

    sw $v0, IBC
    # saving the initial charge only after it passes the capacity check

     # initialise the current battery charge from IBC
    lw $t0, IBC
    sw $t0, charge
    j show_config
    # skipping the error message and going to the accepted settings

bad_ibc:
    li $v0, 4
    la $a0, range_str
    syscall
    # printing the message that IBC must not exceed MBC
    j read_ibc
    # asking for IBC again without asking for PDR and MBC again

show_config:
    # to print the accepted configuration
    li $v0, 4
    la $a0, config_str
    syscall

    # to print drain rate
    li $v0, 4
    la $a0, drain_str
    syscall

    li $v0, 1
    lw $a0, PDR
    syscall

    # to print maximum capacity
    li $v0, 4
    la $a0, maxcharge_str
    syscall

    li $v0, 1
    lw $a0, MBC
    syscall

    # to print initial charge
    li $v0, 4
    la $a0, charge_str
    syscall

    li $v0, 1
    lw $a0, charge
    syscall

    # to print the welcome message
    li $v0, 4
    la $a0, welcome_str
    syscall

    jal init_timer #step 9 qixiong
    j command_loop
    # continue to command prompt

exit_program:
    # to exit
    addi $v0, $0, 10
    # putting service 10 into register v0
    # MARS defines 10 as exit
    # exit is prepared at this line of code, syscall performs it
    syscall


# to read one setting and return a positive integer
# a0 contains the address of the prompt before calling this procedure
# a1 contains the default number before calling this procedure
# v0 contains the selected number when the procedure returns
read_setting:
    addiu $sp, $sp, -12
    # moving the stack pointer down by 12 bytes
    # this makes room for three saved registers, each using 4 bytes

    sw $ra, 8($sp)
    # saving the return address so it can be restored before returning
    sw $s0, 4($sp)
    sw $s1, 0($sp)
    # saving the previous contents of s0 and s1 before using them

    move $s0, $a0
    # copying the prompt address into s0
    move $s1, $a1
    # copying the default value into s1
    # a0 and a1 will be reused for syscalls, so these copies keep the arguments

input_again:
    li $v0, 4
    move $a0, $s0
    syscall
    # printing the prompt whose address was saved in s0

    li $v0, 8
    # service number 8 means read a string
    la $a0, buffer
    # telling MARS where to store the characters that are entered
    li $a1, 64
    # telling service 8 the buffer size, including its ending zero byte
    # a1 now holds a size, while the default number is still saved in s1
    syscall

    la $t0, buffer
    # putting the address of the first character into t0
    lb $t1, 0($t0)
    # reading one byte from that address into t1
    # each character in these inputs uses one byte

    li $t2, 10
    # 10 is the character code for a newline
    beq $t1, $t2, use_default
    # if the first character is a newline, only Enter was pressed

    li $t3, 0
    # starting the number being calculated at zero

parse_loop:
    lb $t1, 0($t0)
    # reading the character at the current address

    beq $t1, $zero, invalid_input
    # a zero byte before the newline means the input may have been cut off
    # rejecting this stops a long input from being accepted using only its start

    li $t2, 10
    beq $t1, $t2, parse_done
    # a newline means all the entered characters have been checked

    blt $t1, 48, invalid_input
    bgt $t1, 57, invalid_input
    # the character codes for the digits 0 to 9 are 48 to 57
    # rejecting anything outside this range, including spaces and minus signs

    addiu $t1, $t1, -48
    # converting the character code into its digit value
    # for example the character 5 has code 53, so 53 minus 48 gives 5

    li $t4, 214748364
    # the largest positive signed 32-bit integer is 2147483647
    # checking before multiplying the current number by 10 and adding a digit
    bgtu $t3, $t4, invalid_input
    # if the current number is already above this limit, another digit is too much
    # bgtu compares the register values as unsigned numbers

    bne $t3, $t4, accumulate
    # if the number is below the limit, any digit from 0 to 9 is safe
    li $t5, 7
    bgtu $t1, $t5, invalid_input
    # if the number equals 214748364, the final digit must be at most 7

accumulate:
    li $t4, 10
    multu $t3, $t4
    # multiplying the number calculated so far by 10
    # multu puts its product in the hi and lo registers
    mflo $t3
    # copying the lower 32 bits of the product from lo into t3
    # the earlier checks make sure the result will fit
    addu $t3, $t3, $t1
    # adding the new digit to the number
    # for example, if t3 was 12 and the next digit is 3, 12 times 10 plus 3 is 123

    addiu $t0, $t0, 1
    # moving the address forward by one byte to the next character
    j parse_loop
    # going back to check that next character

parse_done:
    blez $t3, invalid_input
    # rejecting a result less than or equal to zero
    move $v0, $t3
    # putting the accepted number into the return-value register v0
    j read_done

use_default:
    move $v0, $s1
    # using the saved default number as the return value
    j read_done

invalid_input:
    li $v0, 4
    la $a0, invalid_str
    syscall
    # printing the invalid value message
    j input_again
    # asking for the same setting again

read_done:
    lw $s1, 0($sp)
    lw $s0, 4($sp)
    lw $ra, 8($sp)
    # restoring the register values saved at the start of the procedure
    addiu $sp, $sp, 12
    # moving the stack pointer back to where it was before the procedure
    jr $ra
    # returning to the instruction after the jal that called read_setting
    # v0 still contains the selected number for the caller to store




command_loop:
    jal check_low_mode
    # checking the mode after a command changes the charge or threshold
    jal check_AD
    # starting automatic docking if the charge has dropped below 10% of MBC
    #step 9 qixiong
    j step9_read_start

step9_input_ready:
    la $t0, command_buffer
    lb $t1, 0($t0)

    # R and Q must be followed immediately by a newline.
    lb $t3, 1($t0)
    li $t2, 10
    bne $t3, $t2, check_online_command
    li $t2, 82
    beq $t1, $t2, command_reset
    li $t2, 81
    beq $t1, $t2, quit_rover

check_online_command:
    # All other input is rejected while offline. #Marina contribution
    lw $t5, offline
    bne $t5, $zero, offline_command
    lw $t5, AD_active
    bne $t5, $zero, AD_busy_command
    # work commands are rejected while docking

    # C = Recharge
    li $t2, 67
    beq $t1, $t2, command_recharge
    # C n has an argument, so its own parser checks the remaining characters

    #step 6 Qixiong
    li $t2, 68
    beq $t1, $t2, command_dock

    # L sets the low battery percentage
    li $t2, 76
    # 76 is the ASCII code for the capital letter L
    beq $t1, $t2, command_low

    # A switches automatic docking on and takes no argument
    li $t2, 65
    # 65 is the ASCII code for the capital letter A
    bne $t1, $t2, not_a
    lb $t3, 1($t0)
    li $t2, 10
    beq $t3, $t2, command_ad
    j bad_command

not_a:
    # X drills one sample and takes no argument
    li $t2, 88
    # 88 is the ASCII code for the capital letter X
    bne $t1, $t2, not_drill
    lb $t3, 1($t0)
    li $t2, 10
    beq $t3, $t2, command_drill
    j bad_command

not_drill:
    # U uploads the stored samples and takes no argument
    li $t2, 85
    # 85 is the ASCII code for the capital letter U
    bne $t1, $t2, not_upload
    lb $t3, 1($t0)
    li $t2, 10
    beq $t3, $t2, command_upload
    j bad_command

not_upload:

    #T = Traverse #Marina Contribution
    li $t2, 84
    bne $t1, $t2, not_t
    lb $t3, 1($t0)
    li $t2, 32
    beq $t3, $t2, command_traverse
    j bad_command

not_t:
    # S followed by a space starts a solar command
    li $t2, 83
    bne $t1, $t2, bad_command
    lb $t3, 1($t0)
    li $t2, 32
    beq $t3, $t2, command_solar
    j bad_command


quit_rover:
    # Print goodbye message
    li $v0, 4
    la $a0, goodbye_str
    syscall

    # Exit program
    j exit_program
    # using the original exit instructions from roverv1_peidi.asm

command_reset:                     #pty part 8
lw $t1,offline
lw $t2,was_offline
or $t1,$t1,$t2
sw $t1,was_offline
lw $t0,IBC
sw $t0,charge
sw $zero,offline
sw $zero,half_carry
# starting the half drain calculation again after a reset
sw $zero,AD_active
sw $zero,AD_time_start
sw $zero,AD_elapsed
# a reset also cancels any docking in progress

li $v0,4
la $a0,reset_str
syscall

j command_loop


command_recharge:
    # Expected format: C followed by space and n
    li $t7, 0
    # zero marks a recharge command
    j parse_command_number


#step 6 Qixiong
command_dock:
    li $t7, 3
    j parse_command_number

command_solar:
    li $t7, 1
    j parse_command_number
    # one marks a solar command

command_traverse:
    li $t7, 2
    j parse_command_number

command_low:
    li $t7, 4
    # four marks a low battery setting command
    j parse_command_number
    # using the same number checks as the other commands

parse_command_number:
    la $t0, command_buffer

    lb $t1, 1($t0)
    li $t2, 32
    bne $t1, $t2, bad_command

    # Start reading number at position 2
    addiu $t0, $t0, 2
    li $t3, 0
    li $t6, 0

recharge_parse_loop:
    lb $t1, 0($t0)

    # reject a full command buffer without a newline
    beq $t1, $zero, bad_command
    li $t2, 10
    beq $t1, $t2, recharge_parse_done

    # Check ASCII digit range
    blt $t1, 48, bad_command
    bgt $t1, 57, bad_command

    addiu $t1, $t1, -48

    # Prevent signed 32-bit integer overflow
    li $t4, 214748364
    bgtu $t3, $t4, bad_command
    bne $t3, $t4, recharge_accumulate
    li $t5, 7
    bgtu $t1, $t5, bad_command

recharge_accumulate:
    li $t4, 10
    multu $t3, $t4
    mflo $t3
    addu $t3, $t3, $t1

    addiu $t6, $t6, 1
    addiu $t0, $t0, 1
    j recharge_parse_loop

recharge_parse_done:
    # Require at least one digit and positive n
    beq $t6, $zero, bad_command
    blez $t3, bad_command

#Marina contribution
    # Pass n in $a0
    move $a0, $t3
    li $t1, 2 #Marina Contribution
    beq $t7, $t1, dispatch_traverse #if t7==2 traverse
    #step 6 Qixiong
    li $t2, 3
    beq $t7, $t2, handle_dock
    li $t2, 4
    beq $t7, $t2, handle_low
    # sending the selected percentage to handle_low
    bne $t7, $zero, handle_solar
    li $a1, 0
    # zero selects the recharge message
    jal recharge

    j command_loop

 dispatch_traverse: #Marina Contribution
 jal handle_traverse #Marina Contribution
 j command_loop #Marina Contribution



bad_command:
    lw $t1, offline
    bne $t1, $zero, offline_command
    li $v0, 4
    la $a0, invalid_command_str
    syscall
    j command_loop

offline_command:
    li $v0, 4
    la $a0, offline_msg
    syscall
    j command_loop

AD_busy_command:
    li $v0, 4
    la $a0, AD_busy_str
    syscall
    j command_loop

command_ad:
    # switches automatic docking on, unless the initial charge was already below 10% of MBC
    lw $t1, AD_yes
    bne $t1, $zero, AD_already_on
    lw $a0, IBC
    jal AD_below_10
    bne $v0, $zero, AD_ibc_too_low
    li $t1, 1
    sw $t1, AD_yes
    li $v0, 4
    la $a0, AD_on_str
    syscall
    j command_loop

AD_already_on:
    li $v0, 4
    la $a0, AD_already_str
    syscall
    j command_loop

AD_ibc_too_low:
    li $v0, 4
    la $a0, AD_lowIBC
    syscall
    j command_loop


# recharge
# Input: $a0 = positive recharge amount
# $a1 = 0 for recharge, 1 for solar
# Updates: charge
recharge:
    lw $t0, charge
    lw $t1, MBC

    # Available battery capacity
    subu $t2, $t1, $t0

    # Check if recharge exceeds capacity
    bgtu $a0, $t2, recharge_cap

    addu $t0, $t0, $a0
    sw $t0, charge

    # Print success message
    move $t3, $a0

    beq $a1, $zero, print_recharge_msg
    #step 6 Qixiong
    li $t4, 2
    beq $a1, $t4, print_dock_msg
    li $v0, 4
    la $a0, solar_str
    syscall
    j print_amount

#step 6 Qixiong
print_dock_msg:
    li $v0, 4
    la $a0, dock_str
    syscall
    j print_amount

print_recharge_msg:
    li $v0, 4
    la $a0, recharge_str
    syscall

print_amount:
    li $v0, 1
    move $a0, $t3
    syscall

    li $v0, 4
    la $a0, units_str
    syscall

    jr $ra

recharge_cap:
    sw $t1, charge

    li $v0, 4
    la $a0, cap_str
    syscall

    jr $ra


# to increase charge by twice the solar command number
handle_solar:
    sll $a0, $a0, 1
    # shifting left by one multiplies n by two
    # a valid n is at most 2147483647, so 2*n fits in an unsigned 32-bit word
    # recharge checks the amount against available capacity with bgtu before adding

    li $a1, 1
    # one selects the solar message
    jal recharge

    j command_loop

#Marina Contribution
#handle_traverse
#Input: $a0 = positive n
#Effect: charge = charge - 3n, clamped at 0
# if charge reaches 0, sets offline flag
handle_traverse:
lw $t0, charge
li $t1, 3
multu $a0, $t1
mfhi $t4
mflo $t2
bne $t4, $zero, traverse_offline
bgeu $t2, $t0, traverse_offline
subu $t3, $t0, $t2

sw $t3, charge
li $v0, 4
la $a0, traverse_str
syscall
li $v0, 1
move $a0, $t2
syscall
li $v0, 4
la $a0, units_str
syscall
jr $ra

traverse_offline:
sw $zero, charge
li $t4, 1
sw $t4, offline
li $v0, 4
la $a0, zerobattery
syscall
jr $ra

#step 6 qixiong
handle_dock:
    	sll $a0, $a0, 1
    	li $a1, 2
    	jal recharge
    	j command_loop

# drilling and sample collection commands
command_drill:
    lw $t0, low_mode
    bne $t0, $zero, drill_lb_power
    # drilling is not allowed in low battery mode

    lw $t0, sample_count
    lw $t1, sample_capacity
    bge $t0, $t1, drill_fs
    # the storage is already full

    lw $t2, charge
    lw $t3, drill_cost
    bleu $t2, $t3, drill_fulled
    # not enough charge left, so the rover goes offline

    subu $t2, $t2, $t3
    sw $t2, charge
    addiu $t0, $t0, 1
    sw $t0, sample_count

    li $v0, 4
    la $a0, drill_re_str
    syscall

    li $v0, 1
    lw $a0, sample_count
    syscall

    li $v0, 4
    la $a0, slash_str
    syscall

    li $v0, 1
    lw $a0, sample_capacity
    syscall

    la $a0, newline_str
    j drill_message

drill_fulled:
    sw $zero, charge
    li $t1, 1
    sw $t1, offline
    la $a0, zerobattery
    j drill_message

drill_lb_power:
    la $a0, drill_lb_str
    j drill_message

drill_fs:
    la $a0, drill_fs_str
    j drill_message

command_upload:
    lw $t0, sample_count
    beq $t0, $zero, upload_empty

    sw $zero, sample_count
    li $v0, 4
    la $a0, upload_str
    syscall

    li $v0, 1
    move $a0, $t0
    syscall

    la $a0, newline_str
    j upload_message

upload_empty:
    la $a0, upload_empty_str

upload_message:
    li $v0, 4
    syscall
    j command_loop

drill_message:
    li $v0, 4
    syscall
    j command_loop

handle_low:
    sltiu $t1, $a0, 101
    beq $t1, $zero, low_out_of_range
    # the number parser rejects zero and negative values
    # this check sets the upper limit at 100

    sw $a0, low_level
    move $a1, $a0
    lw $a0, MBC
    jal scale_percent
    sw $v0, low_threshold
    # passing the capacity and percentage to scale_percent
    # saving its whole number result as the threshold

    li $v0, 4
    la $a0, low_set_str
    syscall

    li $v0, 1
    lw $a0, low_level
    syscall
    # printing the selected percentage

    li $v0, 4
    la $a0, low_set_mid_str
    syscall

    li $v0, 1
    lw $a0, low_threshold
    syscall
    # printing the threshold in battery units

    li $v0, 4
    la $a0, low_set_end_str
    syscall

    j command_loop

scale_percent:
    # a0 is the capacity and a1 is a percentage from 1 to 100
    # v0 returns capacity * percentage / 100, rounded down
    multu $a0, $a1
    mfhi $t1
    mflo $t2
    # keeping both halves of the product instead of losing its upper bits
    # the upper half is below 100 for the accepted input range

    move $v0, $zero
    li $t3, 32
    # the upper half starts the remainder
    # dividing the lower half one binary digit at a time

percent_divide:
    srl $t4, $t2, 31
    sll $t2, $t2, 1
    sll $t1, $t1, 1
    or $t1, $t1, $t4
    # bringing the next digit of the product into the remainder

    sll $v0, $v0, 1
    sltiu $t4, $t1, 100
    bne $t4, $zero, percent_next_bit
    addiu $t1, $t1, -100
    ori $v0, $v0, 1
    # subtracting 100 when it fits and putting one into the answer
    # otherwise the new answer digit stays zero

percent_next_bit:
    addiu $t3, $t3, -1
    bne $t3, $zero, percent_divide
    jr $ra

low_out_of_range:
    li $v0, 4
    la $a0, low_range_str
    syscall
    j command_loop

#AD start conditions: 1. AD was switched on with the A command 2. rover is online. 3. AD not already active 4. Charge is greater than 0 5. Charge is below 10% of MBC
check_AD:
    addiu $sp,$sp,-4
    sw $ra,0($sp)

#AD switched on?
    lw $t1,AD_yes
    beq $t1,$zero,AD_check_done

# is machine online?
    lw $t1,offline
    bne $t1,$zero,AD_check_done

#is docking already active?
    lw $t1,AD_active
    bne $t1,$zero,AD_check_done

#if charge is 0
    lw $a0,charge
    beq $a0,$zero,AD_check_done

#if charge is below 10% of MBC
    jal AD_below_10
    beq $v0,$zero,AD_check_done

#AD start: Enter the docking state and resets the 5 second timer
    li $t1,1
    sw $t1,AD_active
    sw $zero, AD_elapsed

    lw $t1,elapsed_seconds
    sw $t1,AD_time_start

    li $v0,4
    la $a0,AD_hint
    syscall

AD_check_done:
    lw $ra,0($sp)
    addiu $sp,$sp,4
    jr $ra

check_low_mode:
    lw $t1, low_level
    beq $t1, $zero, low_check_done
    lw $t2, offline
    bne $t2, $zero, low_check_done
    # checking the mode only when it is enabled and the rover is online

    lw $t1, charge
    lw $t2, low_threshold
    sltu $t3, $t2, $t1
    xori $t3, $t3, 1
    # sltu gives one when the charge is above the threshold
    # flipping that bit gives the required low mode value

    lw $t4, low_mode
    beq $t3, $t4, low_check_done
    sw $t3, low_mode
    sw $zero, half_carry
    # saving a changed mode and starting its drain phase at zero
    # an unchanged mode returns without printing anything

    la $a0, low_off_str
    beq $t3, $zero, low_print_change
    la $a0, low_on_str
    # selecting the message from the new mode value

low_print_change:
    li $v0, 4
    syscall

low_check_done:
    jr $ra
    # t1 to t4, a0 and v0 may change
    # keeping t0, t5 and t6 for the command being typed

print_low_tag:
    lw $t1, offline
    bne $t1, $zero, low_tag_done
    lw $t1, low_mode
    beq $t1, $zero, low_tag_done
    # an offline or normal mode line does not need this tag

    la $a0, low_suffix_str
    li $v0, 4
    syscall

low_tag_done:
    jr $ra

#Automatic Docking(AD)
#check whether charge is lower than 10% of MBC
AD_below_10:
    li $t1,10
    multu $a0,$t1

    mfhi $t2
    bne $t2,$zero,AD_not_below

    mflo $t2
    lw $t3,MBC

    sltu $v0,$t2,$t3 #t2<t3=1
    jr $ra

AD_not_below:
    li $v0,0
    jr $ra

#step 9 qixiong Contribution
# Mission clock, keyboard polling and telemetry
# Assemble first then open Tools-> Keyboard and Display MMIO Simulator,then click run
# $t0 = where to store the next character
# $t6 = number of characters stored
# $t5 = 1 if the command is too long (exceeds)
init_timer:
	li $v0, 30
	syscall

	sw $a0, last_tick_ms
	sw $zero, elapsed_seconds

	jr $ra


#step 9 qixiong
step9_read_start:
	la $t0, command_buffer
	li $t6, 0
	li $t5, 0
	sb $zero, 0($t0)

#step 9 qixiong
step9_poll:
	li $t1, 0xFFFF0000
	lw $t2, 0($t1)
	andi $t2, $t2, 1
  	beq $t2, $zero, step9_no_key

    	lw $t3, 4($t1)
    	andi $t3, $t3, 255

    	li $t4, 10
    	beq $t3, $t4, step9_input_done

    	li $t4, 13
    beq $t3, $t4, step9_no_key
		li $t4, 8
		beq $t3, $t4, step9_backspace
		li $t4, 127
		beq $t3, $t4, step9_backspace

		lw $t4, line_open

		bne $t4, $zero, step9_store
		li $v0, 4
		la $a0, step9_prompt_str
		syscall
		li $t4, 1
		sw $t4, line_open

step9_store:
    bne $t5, $zero, step9_no_key
    	li $t4, 62
    	bgeu $t6, $t4, step9_too_long
    	# Reject the whole command if another character exceeds the limit.

    	sb $t3, 0($t0)
    	sb $zero, 1($t0)
    	addiu $t0, $t0, 1
    	addiu $t6, $t6, 1
    	li $v0, 11
    	move $a0, $t3
    	syscall

    j step9_no_key

#step 9 qixiong
step9_input_done:
    beq $t6, $zero, step9_no_key
		li $t4, 10
    	sb $t4, 0($t0)
    	addiu $t0, $t0, 1
    	sb $zero, 0($t0)

    	li $v0, 11
    	li $a0, 10
    	syscall
    	sw $zero, line_open
		bne $t5, $zero, bad_command

    	j step9_input_ready

#step 9 qixiong
step9_too_long:
    	li $t5, 1
    j step9_no_key

step9_backspace:
	beq $t6, $zero, step9_no_key
	bne $t5, $zero, step9_no_key
	addiu $t0, $t0, -1
	addiu $t6, $t6, -1
	sb $zero, 0($t0)

	li $v0, 4
	la $a0, newline_str
 	syscall
	la $a0, step9_prompt_str
	syscall
	la $a0, command_buffer
	syscall

	j step9_no_key


#step9 qixiong
step9_no_key:
    	li $v0, 30
    	syscall
    	lw $t1, last_tick_ms
    	subu $t2, $a0, $t1
    	li $t3, 1000
    	bltu $t2, $t3, step9_sleep

    	addu $t1, $t1, $t3
    	sw $t1, last_tick_ms    # Advance by exactly one second, retaining any remaining milliseconds.

    	jal step9_tick
    	j step9_poll

step9_sleep:
	li $v0, 32
	li $a0, 1
	syscall

	j step9_poll


#Marina contribution
#adds 2 units and prevents charge exceeding MBC
AD_tick:
    addiu $sp, $sp, -4
    sw $ra, 0($sp)

    lw $t1, charge
    lw $t2, MBC
    lw $t3, AD_charge_rate

    addu $t1, $t1, $t3
    bgtu $t1, $t2, AD_cap
    j AD_store

AD_cap:
    move $t1, $t2


AD_store:
    sw $t1, charge
    jal check_low_mode

    lw $t1, AD_elapsed
    addiu $t1, $t1, 1
    sw $t1, AD_elapsed

    li $t2, 5
    bltu $t1, $t2, AD_done

    #ends AD after 5 seconds
    sw $zero, AD_active
    sw $zero, AD_elapsed
    sw $zero, AD_time_start

    li $v0, 4
    la $a0, AD_complete_str
    syscall

#returns to step 9 tick
AD_done:
    lw $ra, 0($sp)
    addiu $sp, $sp, 4
    jr $ra

#step 9 qixiong
# update time, reduce charge and print telemetry
# save $t0, $t5 and $t6 to keep the current input
# save $ra before calling step9_print_two_digits
# changes $t1-$t4, $a0, $v0, HI and LO
step9_tick:
	addiu $sp, $sp, -16
	sw $ra, 12($sp)
	sw $t0, 8($sp)
	sw $t5, 4($sp)
	sw $t6, 0($sp)

	lw $t1, elapsed_seconds
	addiu $t1, $t1, 1
	sw $t1, elapsed_seconds

	lw $t1, line_open
	beq $t1, $zero, step9_check_drain
	li $v0, 4
	la $a0, newline_str
	syscall

step9_check_drain:
    lw $t1, AD_active
    beq $t1, $zero, step9_normal_drain
    jal AD_tick
    j step9_print_telemetry
    # docking pauses the drain and charges the battery instead

step9_normal_drain:
	lw $t1, offline
	bne $t1, $zero, step9_offline_tick
	lw $t1, was_offline
	sw $zero, was_offline
	bne $t1, $zero, step9_print_telemetry

	lw $t1, charge
	lw $t2, PDR
    lw $t3, low_mode
    beq $t3, $zero, step9_compare_drain
    # normal mode uses the full PDR already in t2

    andi $t3, $t2, 1
    srl $t2, $t2, 1
    # t3 says whether PDR is odd
    # t2 starts with the whole number part of half PDR

    lw $t4, half_carry
    and $t4, $t4, $t3
    addu $t2, $t2, $t4
    # an odd PDR adds one extra unit on every second low mode tick
    # an even PDR always uses the whole number half without an extra unit

    xor $t4, $t4, $t3
    sw $t4, half_carry
    # toggling the phase for an odd PDR and keeping it zero for an even PDR

step9_compare_drain:
	bgtu $t1, $t2, step9_drain
	j step9_natural_offline


step9_drain:
	subu $t1, $t1, $t2
	sw $t1, charge
    jal check_low_mode
    # checking whether the drain has brought the charge to the threshold
    jal check_AD
    # starting automatic docking if the drain has brought the charge below 10% of MBC
	j step9_print_telemetry

step9_natural_offline:
	sw $zero, charge
	li $t1, 1
	sw $t1, offline
	li $v0, 4
	la $a0, zerobattery
	syscall

step9_offline_tick:
	li $t1, 1
	sw $t1, was_offline


step9_print_telemetry:
	li $v0, 4
	la $a0, time_prefix_str
	syscall

	lw $t1, elapsed_seconds
	li $t2, 60
	divu $t1, $t2
	mflo $a0
    # lo = minutes
	jal step9_print_two_digits

	li $v0, 4
	la $a0, colon_str
	syscall

	lw $t1, elapsed_seconds
	li $t2, 60
	divu $t1, $t2
	mfhi $a0
    # hi = seconds left over
	jal step9_print_two_digits

	li $v0, 4
	la $a0, telemetry_charge_str
	syscall
	li $v0, 1
	lw $a0, charge
	syscall
 	li $v0, 4
	la $a0, slash_str
	syscall
	li $v0, 1
	lw $a0, MBC
 	syscall

    jal print_low_tag
    # printing any low power tag before the existing offline check

	lw $t1, offline
	beq $t1, $zero, step9_reprint
	li $v0, 4
	la $a0, offline_suffix_str
	syscall


step9_reprint:
	li $v0, 4
	la $a0, newline_str
	syscall

	la $a0, step9_prompt_str
	syscall

    li $t1, 1
	sw $t1, line_open
	li $v0, 4
	la $a0, command_buffer
	syscall

	lw $t6, 0($sp)
	lw $t5, 4($sp)
	lw $t0, 8($sp)
	lw $ra, 12($sp)
	addiu $sp, $sp, 16

	jr $ra


#step 9 qixiong
# Input: $a0 = number to print, with a leading zero if it is below 10
step9_print_two_digits:
	move $t4, $a0
	li $t3, 10
	bgeu $t4, $t3, step9_two_digits_number
	li $v0, 11
	li $a0, 48
	syscall

step9_two_digits_number:
	li $v0, 1
	move $a0, $t4
	syscall
	jr $ra
