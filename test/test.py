import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge


async def reset_dut(dut):

    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0

    # ASSERT reset
    dut.rst_n.value = 1

    for _ in range(3):
        await RisingEdge(dut.clk)

    # RELEASE reset
    dut.rst_n.value = 0

    for _ in range(3):
        await RisingEdge(dut.clk)


# ============================================================
# TEST 1: Floor 5 from reset
# ============================================================
@cocotb.test()
async def test_floor_up_from_reset(dut):

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    await reset_dut(dut)

    em = dut.user_project.em

    # request floor 5 -> bit 4
    dut.ui_in.value = 0b00010000

    reached = False
    moved = False

    for _ in range(300):
        await RisingEdge(dut.clk)

        floor = int(em.current_floor.value)
        idle = int(em.idle_display.value)

        if floor > 0:
            moved = True
            assert idle == 0, "Should NOT be idle while moving"

        if floor == 5:
            reached = True
            break

    assert moved, "Elevator never moved"
    assert reached, "Did not reach floor 5"

    # settle
    for _ in range(5):
        await RisingEdge(dut.clk)

    assert int(em.current_floor.value) == 5
    assert int(em.idle_display.value) == 1


# ============================================================
# TEST 2: Move up to 8 then down to 2
# ============================================================
@cocotb.test()
async def test_floor_down_from_top(dut):

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    await reset_dut(dut)

    em = dut.user_project.em

    # go to floor 8
    dut.ui_in.value = 0b10000000

    for _ in range(500):
        await RisingEdge(dut.clk)
        if int(em.current_floor.value) == 8:
            break

    assert int(em.current_floor.value) == 8, "Failed to reach floor 8"

    for _ in range(5):
        await RisingEdge(dut.clk)

    # request floor 2
    dut.ui_in.value = 0b00000010

    descended = False

    for _ in range(500):
        await RisingEdge(dut.clk)

        floor = int(em.current_floor.value)

        if floor < 8:
            descended = True

        if floor == 2:
            break

    assert descended, "Did not descend"
    assert int(em.current_floor.value) == 2

    for _ in range(5):
        await RisingEdge(dut.clk)

    assert int(em.idle_display.value) == 1


# ============================================================
# TEST 3: Illegal input (multiple buttons)
# ============================================================
@cocotb.test()
async def test_illegal_input(dut):

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    await reset_dut(dut)

    em = dut.user_project.em

    dut.ui_in.value = 0b00000011  # illegal: multiple buttons

    start_floor = int(em.current_floor.value)
    start_state = int(em.current_state.value)

    for _ in range(80):
        await RisingEdge(dut.clk)

        assert int(em.current_floor.value) == start_floor
        assert int(em.current_state.value) == start_state

    # final expected stable state
    assert int(em.current_floor.value) == 0
    assert int(em.idle_display.value) == 1


# ============================================================
# Deliberate negative test
# ============================================================
@cocotb.test()
async def test_invalid_input_should_not_map_to_floor_zero(dut):

    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())

    await reset_dut(dut)

    em = dut.user_project.em

    # illegal input (multiple buttons)
    dut.ui_in.value = 0b00000011

    for _ in range(20):
        await RisingEdge(dut.clk)

        # BUG EXPECTATION:
        # system should NOT treat this as floor 0 request

        assert int(em.current_floor.value) != 0, \
            "Illegal input incorrectly maps to floor 0 (design bug)"