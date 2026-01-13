Below is a synthesizable Verilog reference design that matches what you described: a UART IP core “secured” by a SHA-512 digest/signature block, exposed over an AMBA AXI4-Lite register interface (works well on Artix-7 XC7A35T). It follows the “SHA-512 → 512-bit digest → use digest to drive signature/constraints” idea described in your report/ppt. 


Notes (kept minimal):

This is a clean hardware template you can drop into Vivado.

To keep it practical in RTL, the SHA block below expects a single 1024-bit already-padded message block (common in FPGA accelerators). If you want on-chip padding too, say so and I’ll extend it.

The “signature embed” step here is implemented as digest→positions→mask/lock policy (a practical proxy for the HLS CIG/register-allocation embedding described in the report). You can replace that policy with your exact constraint/placement flow.