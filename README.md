# I2C

## Overview

SystemVerilog로 구현한 I2C Master/Slave. 기본 I2C RTL과 AXI4-Lite 기반 I2C Master를 포함하며, byte 단위의 read/write, ACK/NACK, repeated START 및 STOP 동작을 지원함.

기본 I2C 설계는 Master와 Slave 간 통신 구조로 구성함. AXI4-Lite 설계는 MicroBlaze CPU에서 레지스터를 통해 I2C 명령과 송수신 데이터를 제어할 수 있도록 구성함.

## Specifications

- I2C Master 및 Slave RTL
- 8비트 데이터 송수신
- 7비트 Slave address
- START, repeated START 및 STOP 지원
- Master write 및 read 동작
- ACK/NACK 송수신
- Open-drain SDA 제어
- 100 MHz 시스템 클럭 기준 100 kHz SCL 생성
- AXI4-Lite 기반 I2C Master 제어
- MicroBlaze 기반 bare-metal C application
- Synopsys VCS/Verdi 및 UVM 기반 기능 검증
- I2C Slave 7-Segment Display 출력 모듈

## I2C Architecture

I2C Master는 명령 입력에 따라 START, WRITE, READ, STOP 상태를 순차적으로 수행함. `busy`는 I2C transaction 진행 상태를 나타내며, 각 명령 완료 시 `done`을 1 clock 동안 출력함.

SDA는 open-drain 방식으로 제어함. 출력값이 `0`인 경우 SDA를 Low로 구동하고, 출력값이 `1`인 경우 high-impedance 상태로 전환하여 bus를 release함.

## I2C Master

`I2C/rtl/i2c_master.sv`는 외부 SDA pin을 처리하는 `I2C_Master`와 I2C protocol을 수행하는 `i2c_master`로 구성함.

| 신호 | 방향 | 설명 |
| --- | --- | --- |
| `cmd_start` | Input | START 또는 repeated START 요청 |
| `cmd_write` | Input | 1 byte write 요청 |
| `cmd_read` | Input | 1 byte read 요청 |
| `cmd_stop` | Input | STOP 요청 |
| `tx_data[7:0]` | Input | 송신 데이터 |
| `ack_in` | Input | Read 이후 Master 응답, `0=ACK`, `1=NACK` |
| `busy` | Output | I2C transaction 진행 상태 |
| `done` | Output | 명령 완료 pulse |
| `ack_out` | Output | Slave 응답, `0=ACK`, `1=NACK` |
| `rx_data[7:0]` | Output | 수신 데이터 |
| `scl` | Output | I2C serial clock |
| `sda` | Inout | I2C serial data |

Master FSM은 `IDLE`, `START`, `WAIT_CMD`, `DATA`, `DATA_ACK`, `STOP` 상태로 구성함. SCL 한 주기를 4개의 quarter tick으로 분할하여 SDA 출력, SCL edge 및 data sampling 시점을 제어함.

## I2C Slave

`I2C/rtl/i2c_slave.sv`는 SDA 입출력 처리와 I2C Slave 동작을 제어하는 FSM으로 구성함. Slave Address는 `SLAVE_ADDR` 파라미터로 설정하며 기본값은 `7'h60`임.

| 신호 | 방향 | 설명 |
| --- | --- | --- |
| `tx_data[7:0]` | Input | Master read 시 전송할 데이터 |
| `rx_data[7:0]` | Output | Master로부터 수신한 데이터 |
| `busy` | Output | Slave 동작 상태 |
| `valid` | Output | 수신 데이터 유효 pulse |
| `scl` | Input | I2C serial clock |
| `sda` | Inout | I2C serial data |

SCL과 SDA를 시스템 클럭에 동기화한 후 edge를 검출함. START 수신 후 address와 R/W bit를 확인하며, address가 일치하면 ACK를 출력하고 read 또는 write 상태로 전이함.

Master write 동작에서는 SDA를 통해 수신한 8비트 데이터를 `rx_data`에 저장하고 `valid`를 출력함. Master read 동작에서는 `tx_data`를 MSB first 방식으로 전송하고 Master의 ACK/NACK를 확인함.

## AXI4-Lite Interface

`AXI4_I2C`는 I2C Master core와 AXI4-Lite Slave register interface를 결합한 설계임.

| Offset | Register | 비트 구성 |
| --- | --- | --- |
| `0x00` | Control | `[0]=START`, `[1]=WRITE`, `[2]=READ`, `[3]=STOP`, `[4]=NACK` |
| `0x04` | TX Data | `[7:0]=tx_data` |
| `0x08` | Status/RX | `[0]=busy`, `[1]=done`, `[2]=ack_out`, `[15:8]=rx_data` |
| `0x0C` | - | - |

`AXI4_I2C/src/main.c`에서 Slave address `0x60`, `0x61`에 대한 byte read/write 함수를 구현함. UART 입력으로 Slave를 선택하고 7-Segment Display 데이터 write, switch 데이터 read 및 display clear 동작을 수행함.

## Verification

I2C Master/Slave 통합 모듈과 AXI4-Lite I2C Master를 각각 독립된 UVM testbench에서 검증함. Synopsys VCS에서 테스트를 실행하고 FSDB 파형을 생성하여 Verdi에서 동작과 Coverage를 확인함. 기본 통합 테스트는 최종 송수신 데이터를 수집하고, AXI4-Lite 테스트는 I2C bus transaction을 수집하여 Scoreboard에서 예상값과 비교함.

### I2C Master/Slave Test

Slave Address `0x60`으로 연결한 Master/Slave 통합 모듈에서 Write, Read 및 Random Read/Write 동작을 검증함.

| Test | Transaction | 검증 내용 |
| --- | --- | --- |
| Write Only Test | 1,000 | 연속적인 Write 동작과 Slave 수신 데이터 확인 |
| Read Only Test | 1,000 | 연속적인 Read 동작과 Master 수신 데이터 확인 |
| Random R/W Test | 1,000 | Read/Write 랜덤 혼합 동작 확인 |

Driver에서 Write/Read 제어 신호와 8비트 데이터를 입력함. Scoreboard에서 Write 동작은 Slave가 수신한 출력 데이터, Read 동작은 Master가 수신한 출력 데이터를 예상값과 비교함.

### AXI4-Lite I2C Master Test

Slave Address `0x60`을 대상으로 AXI4-Lite 레지스터 접근과 I2C Write/Read 동작을 통합 검증함.

| Test | Transaction | 검증 내용 |
| --- | --- | --- |
| AXI4-Lite Random Transfer Test | 1,000 | 랜덤 Write/Read 선택과 8비트 데이터 전송 |

Control 및 TX Data 레지스터 Write와 Status/RX 레지스터 Read를 통해 I2C transaction을 제어함. I2C Address, R/W bit, 정상 ACK 응답, Read 종료 NACK, bus data 및 `STATUS[15:8]`의 RX Data를 예상값과 비교함.

### Functional Coverage

| 검증 대상 | Coverpoint | 검증 범위 |
| --- | --- | --- |
| I2C Master/Slave | Operation | Write, Read |
| I2C Master/Slave | Data Pattern | `00`, `01`, `FF`, `55`, `AA`, Low, Mid, High |
| I2C Master/Slave | Cross Coverage | Operation x Data Pattern |
| AXI4-Lite I2C Master | R/W Operation | Write, Read |
| AXI4-Lite I2C Master | Data Pattern | `00`, `FF`, Low, Mid, High |
| AXI4-Lite I2C Master | Cross Coverage | R/W Operation x Data Pattern |

## Verification Results

I2C Master/Slave 통합 모듈과 AXI4-Lite I2C Master에서 예상 데이터와 실제 출력값을 비교한 결과, 모든 테스트가 mismatch 없이 Pass함.

| 검증 대상 | Test | 결과 | Coverage |
| --- | --- | --- | --- |
| I2C Master/Slave | Write Only Test | Pass | ≈ 67% |
| I2C Master/Slave | Read Only Test | Pass | ≈ 67% |
| I2C Master/Slave | Random R/W Test | Pass | ≈ 98% |
| AXI4-Lite I2C Master | AXI4-Lite Random Transfer Test | Pass | 100% |

Write Only Test와 Read Only Test는 한 종류의 Operation만 수행하므로 반대 Operation과 Data Pattern의 Cross Coverage가 발생하지 않아 ≈ 67%의 Coverage를 달성함.

Random R/W Test는 Write와 Read를 모두 수행하여 Operation과 Data Pattern 조합을 검증하였으며, ≈ 98%의 Coverage를 달성함.

AXI4-Lite I2C Master는 AXI4-Lite Random Transfer Test에서 정의한 Covergroup 기준 100% Coverage를 달성함.

## FPGA Board Test

RTL simulation과 UVM 검증 이후 FPGA 보드에서 기본 I2C Master/Slave와 AXI4-Lite I2C Master의 실제 입출력 동작을 확인함.

### I2C Master/Slave Demo

`I2C/demo_i2c/zyro_i2c_mpu6050.sv`와 `I2C/demo_i2c/demo_i2c_slave.sv`를 이용하여 스위치와 LED 기반의 I2C 통신을 검증함.

`demo_i2c_master`는 `mode_sw` 입력으로 Write 또는 Read 동작을 선택함. Write 동작에서는 Master 측의 8비트 switch 값을 Slave로 전송하고, Read 동작에서는 Slave 측의 switch 값을 수신하여 Master LED에 출력함.

`demo_i2c_slave`는 Master로부터 수신한 데이터를 Slave LED에 출력하고, Slave 측의 switch 값을 Master에 반환함. 기본 Slave Address는 `0x60`임.

| 테스트 항목 | 확인 내용 | 결과 |
| --- | --- | --- |
| Master Write | Master switch 값이 Slave LED에 출력됨 | Pass |
| Master Read | Slave switch 값이 Master LED에 출력됨 | Pass |
| Read/Write 선택 | `mode_sw`에 따라 Write 또는 Read 동작이 수행됨 | Pass |

동일한 Master 데모에서 MPU6050의 Slave Address `0x68`과 `WHO_AM_I` Register `0x75`를 이용한 센서 통신도 확인함.

| 테스트 항목 | 확인 내용 | 결과 |
| --- | --- | --- |
| MPU6050 Address | Slave Address `0x68`에 대한 ACK 응답 확인 | Pass |
| WHO_AM_I Read | Register `0x75`를 Read하여 응답값 `0x68`을 LED에 출력 | Pass |

### AXI4-Lite I2C Master Demo

`AXI4_I2C`의 I2C Master와 `I2C/demo_i2c/i2c_slave_fnd.sv`를 연결하여 AXI4-Lite register 제어 및 실제 I2C 통신을 검증함.

`demo_i2c_slave_fnd`는 Slave Address `0x60`과 `0x61`에 대응하는 두 개의 I2C Slave를 구성함. 각 Slave는 Master로부터 수신한 8비트 데이터를 7-Segment Display에 표시하고, Slave 측 switch 값을 Read 응답 데이터로 반환함.

MicroBlaze CPU에서 Vitis bare-metal application을 실행함. UART terminal에서 명령과 송신 문자를 입력하고 AXI4-Lite I2C register를 제어함.

| 테스트 항목 | 확인 내용 | 결과 |
| --- | --- | --- |
| UART Terminal | 명령어 입력, Slave 선택 및 Write/Read 응답 출력 | Pass |
| Slave 선택 | Address `0x60` 또는 `0x61`을 이용한 대상 Slave 선택 | Pass |
| I2C Write | UART로 입력한 문자가 선택된 Slave의 FND에 정상 표시됨 | Pass |
| I2C Read | 선택된 Slave의 switch 조작값이 Master RX Data로 정상 수신됨 | Pass |
| Clear | UART에서 `5` 입력 시 두 Slave FND가 `0000`으로 초기화됨 | Pass |

UART terminal에서 `1` 또는 `2`를 입력하여 Slave 1과 Slave 2에 데이터를 Write하고, `3` 또는 `4`를 입력하여 각 Slave의 switch 값을 Read함. `5` 입력 시 두 Slave에 `0x00`을 전송하여 FND 출력을 초기화함.

## Directory Structure

```text
I2C/
├── I2C/
│   ├── rtl/
│   │   ├── i2c_master.sv
│   │   ├── i2c_slave.sv
│   │   └── i2c_top.sv
│   ├── tb/
│   │   └── tb_I2C_MASTER.sv
│   └── demo_i2c/
│       ├── btn_debouncer.sv
│       ├── demo_i2c_slave.sv
│       ├── i2c_slave_fnd.sv
│       └── zyro_i2c_mpu6050.sv
└── AXI4_I2C/
    ├── hdl/
    │   ├── i2c_master.sv
    │   └── i2c_master_slave_lite_v1_0_S00_AXI.v
    ├── tb/
    │   └── tb_i2c_master.sv
    └── src/
        └── main.c
```
