// Slot indices matching upstream gambit `slots!` order.
const S_T : Int = 0
const S_SHOCK : Int = 1
const S_FLASH : Int = 2
const S_QX : Int = 3
const S_QY : Int = 4
const S_QZ : Int = 5
const S_QC : Int = 6
const S_QS : Int = 7
const S_QYC : Int = 8
const S_QYS : Int = 9
const S_HC : Int = 10
const S_HS : Int = 11
const S_HPC : Int = 12
const S_HPS : Int = 13
const S_HYC : Int = 14
const S_HYS : Int = 15
const S_FY : Int = 16
const S_FC : Int = 17
const S_FS : Int = 18
const S_BC : Int = 19
const S_BS : Int = 20
const S_C0Y : Int = 21
const S_C1Y : Int = 22
const S_C2Y : Int = 23
const S_C0C : Int = 24
const S_C0S : Int = 25
const S_C1C : Int = 26
const S_C1S : Int = 27
const S_C2C : Int = 28
const S_C2S : Int = 29
const S_C0YC : Int = 30
const S_C0YS : Int = 31
const S_C1YC : Int = 32
const S_C1YS : Int = 33
const S_C2YC : Int = 34
const S_C2YS : Int = 35
const S_CBC : Int = 36
const S_CBS : Int = 37
const S_GC : Int = 38
const S_GS : Int = 39
const S_GBEND : Int = 40
const S_KY : Int = 41
const S_KC : Int = 42
const S_KS : Int = 43
const S_LX : Int = 44
const S_LY : Int = 45
const S_LZ : Int = 46
const S_CX : Int = 47
const S_CY : Int = 48
const S_CZ : Int = 49
const S_MARCH : Int = 50
const S_REFLECT : Int = 51
const S_SHADOWS : Int = 52
const S_BOUNCES : Int = 53
const S_TAPS : Int = 54

const N_SLOTS : Int = 55

fn slot_names() -> Array[String] {
  [
  "T",
  "SHOCK",
  "FLASH",
  "QX",
  "QY",
  "QZ",
  "QC",
  "QS",
  "QYC",
  "QYS",
  "HC",
  "HS",
  "HPC",
  "HPS",
  "HYC",
  "HYS",
  "FY",
  "FC",
  "FS",
  "BC",
  "BS",
  "C0Y",
  "C1Y",
  "C2Y",
  "C0C",
  "C0S",
  "C1C",
  "C1S",
  "C2C",
  "C2S",
  "C0YC",
  "C0YS",
  "C1YC",
  "C1YS",
  "C2YC",
  "C2YS",
  "CBC",
  "CBS",
  "GC",
  "GS",
  "GBEND",
  "KY",
  "KC",
  "KS",
  "LX",
  "LY",
  "LZ",
  "CX",
  "CY",
  "CZ",
  "MARCH",
  "REFLECT",
  "SHADOWS",
  "BOUNCES",
  "TAPS",
]
}
