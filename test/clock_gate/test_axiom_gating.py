# =============================================================================
# test_axiom_gating.py - Test AXIOM clock gating
# =============================================================================
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge
from cocotb.binary import BinaryValue

CLK_PERIOD_NS = 10

@cocotb.test()
async def test_axiom_clock_gating(dut):
    """Test that AXIOM clock can be gated properly."""
    
    # Start clock
    cocotb.start_soon(Clock(dut.clk, CLK_PERIOD_NS, units="ns").start())
    
    # Reset
    dut.rst_n.value = 0
    for _ in range(5):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    for _ in range(5):
        await RisingEdge(dut.clk)
    
    dut._log.info("=== AXIOM Clock Gating Test ===")
    
    # Test 1: Enable AXIOM (clock active)
    dut.axiom_enable.value = 1
    await RisingEdge(dut.clk)
    assert dut.clock_gate_active.value == 0, "Clock should be active when enable=1"
    dut._log.info("✅ AXIOM clock ACTIVE (enable=1)")
    
    # Test 2: Disable AXIOM (clock gated)
    dut.axiom_enable.value = 0
    await RisingEdge(dut.clk)
    assert dut.clock_gate_active.value == 1, "Clock should be gated when enable=0"
    dut._log.info("✅ AXIOM clock GATED (enable=0)")
    
    # Test 3: Re-enable AXIOM
    dut.axiom_enable.value = 1
    await RisingEdge(dut.clk)
    assert dut.clock_gate_active.value == 0, "Clock should be active again"
    dut._log.info("✅ AXIOM clock ACTIVE again (enable=1)")
    
    dut._log.info("=== All clock gating tests PASSED! ===")


@cocotb.test()
async def test_elevator_works_with_gating(dut):
    """Test that elevator works even when AXIOM clock is gated."""
    
    # Start clock
    cocotb.start_soon(Clock(dut.clk, CLK_PERIOD_NS, units="ns").start())
    
    # Reset
    dut.rst_n.value = 0
    for _ in range(5):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    for _ in range(5):
        await RisingEdge(dut.clk)
    
    dut._log.info("=== Elevator with AXIOM Gating Test ===")
    
    # Gate AXIOM clock
    dut.axiom_enable.value = 0
    await RisingEdge(dut.clk)
    assert dut.clock_gate_active.value == 1, "AXIOM clock should be gated"
    dut._log.info("✅ AXIOM clock gated")
    
    # Request elevator to move
    dut.request_strobe.value = 1
    dut.requested_floor.value = 5
    await RisingEdge(dut.clk)
    dut.request_strobe.value = 0
    
    # Wait for elevator to move
    for _ in range(50):
        await RisingEdge(dut.clk)
    
    # Check elevator reached floor
    assert dut.current_floor.value == 5, "Elevator should have moved to floor 5"
    dut._log.info("✅ Elevator moved to floor 5 (AXIOM clock gated)")
    
    # Verify door opened
    assert dut.door_open.value == 1, "Door should be open"
    dut._log.info("✅ Door opened correctly")
    
    dut._log.info("=== Elevator with AXIOM gating test PASSED! ===")
