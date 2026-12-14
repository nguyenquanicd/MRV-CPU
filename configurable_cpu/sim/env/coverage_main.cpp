#include "Vtb.h"
#include "verilated.h"
#include "verilated_cov.h"

int main(int argc, char** argv) {
    VerilatedContext context;
    context.commandArgs(argc, argv);
    Vtb bench{&context};
    while (!context.gotFinish()) {
        bench.eval();
        if (context.gotFinish() || !bench.eventsPending()) {
            break;
        }
        context.time(bench.nextTimeSlot());
    }
    bench.final();
    if (!context.gotFinish()) {
        return 2;
    }
    context.coveragep()->write("coverage.dat");
    return 0;
}
