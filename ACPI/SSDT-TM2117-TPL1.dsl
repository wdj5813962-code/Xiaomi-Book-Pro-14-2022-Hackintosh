DefinitionBlock ("", "SSDT", 2, "XMCC", "TPL1FIX", 1)
{
 External (\_SB.PC00.I2C1.TPL1, DeviceObj)
 External (\_SB.PC00.I2C1.TPL1.XCRS, MethodObj)
 External (\_SB.PC00.I2C1.TPL1.SBFG, BuffObj)
 External (\_SB.PC00.I2C1.TPL1.SBFI, BuffObj)
 External (\_SB.PC00.I2CM, MethodObj)
 External (\TPLM, FieldUnitObj)
 Scope (\_SB.PC00.I2C1.TPL1) {
  Method (_CRS, 0, Serialized) {
   If (_OSI ("Darwin")) {
    Local0 = \_SB.PC00.I2CM (One, 0x5D, 400000)
    If (\TPLM == Zero) { Return (ConcatenateResTemplate (Local0, SBFG)) }
    Return (ConcatenateResTemplate (Local0, SBFI))
   }
   Return (XCRS ())
  }
 }
}
