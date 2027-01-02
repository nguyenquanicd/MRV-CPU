# 800 MHz ASIC sign-off input checklist

Use this checklist for the selected `configurable_cpu` M2 implementation. The functional `i_clk_core` target is **800 MHz (1.25 ns)**. The [M2 synthesis report](M2-SYNTHESIS-REPORT.md) records generic CPU cell count and logic depth. The [timing integration specification](VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md#17-physical-design-and-timing-integration) defines the ROM and SoC interface assumptions.

## Implementation and characterization

- [ ] Freeze the production RTL revision, SoC top and filelist, M2 parameter overrides, fetch route, ROM interface, and bindings for APB, reset and IRQ.
- [ ] Supply the target process and approved cell list. Include standard-cell Liberty views with area and timing for each setup and hold process, voltage and temperature corner.
- [ ] Supply the ROM wrapper, pin mapping and characterized views. For a synchronous macro, include address and enable setup/hold, clock-to-data, output loading limits, minimum cycle time and clock pulse widths. For combinational ROM, supply a characterized address-to-data path or its mapped implementation. Include the macro physical view when reporting total area.
- [ ] Supply the sign-off mode and corner matrix. Map each scenario to its standard-cell and ROM libraries, interconnect corner, voltage or power state and any required variation derates.

## Constraints and extracted design

- [ ] Supply the production SDC with the 1.25 ns functional clock, related and generated clocks, latency, uncertainty, and functional and test mode constraints.
- [ ] Set min/max timing budgets for ROM and APB. Include input transitions and output loads, clock relationships at the interfaces, reset release timing, and the asynchronous IRQ entry policy.
- [ ] Review exceptions against the implemented paths. Time the IRQ synchronizer after its first stage, and document any approved first-stage exception. Justify each multicycle exception through the design's launch and capture behavior.
- [ ] Supply the routed gate-level netlist with the implemented clock tree and the extracted SPEF for each required RC corner.

## Sign-off evidence to retain

- [ ] Record the RTL, netlist, library, SPEF and constraint revisions used, along with tool versions, scenarios and the cell-area report.
- [ ] Retain setup and hold results, worst and total negative slack, representative critical paths, and applicable ROM timing and clock checks for each scenario. Check constraint coverage and document the disposition of unconstrained endpoints or violations.
- [ ] Record the implementation timing decision for the 1.25 ns requirement. [OpenSTA input and timing-check reference](https://openroad.readthedocs.io/en/latest/main/openroad/sta/README.html)
