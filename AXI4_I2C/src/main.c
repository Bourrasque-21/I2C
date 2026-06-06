#include <stdint.h>
#include "sleep.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"

#define I2C_BASEADDR XPAR_I2C_MASTER_0_BASEADDR

#define I2C_REG_CTRL   0x00U
#define I2C_REG_TX     0x04U
#define I2C_REG_STATUS 0x08U

#define I2C_CTRL_START 0x01U
#define I2C_CTRL_WRITE 0x02U
#define I2C_CTRL_READ  0x04U
#define I2C_CTRL_STOP  0x08U
#define I2C_CTRL_NACK  0x10U

#define I2C_STATUS_ACK_OUT 0x04U
#define I2C_STATUS_RX_MASK 0x0000ff00U

#define I2C_SLV1_ADDR 0x60U
#define I2C_SLV2_ADDR 0x61U

static uint32_t I2C_ReadStatus(void)
{
    return Xil_In32(I2C_BASEADDR + I2C_REG_STATUS);
}

static uint8_t I2C_GetRxData(void)
{
    return (uint8_t)((I2C_ReadStatus() & I2C_STATUS_RX_MASK) >> 8);
}

static int I2C_IsAck(void)
{
    return ((I2C_ReadStatus() & I2C_STATUS_ACK_OUT) == 0U);
}

static void I2C_PulseCtrl(uint32_t ctrl, uint32_t wait_us)
{
    Xil_Out32(I2C_BASEADDR + I2C_REG_CTRL, ctrl);
    usleep(2);
    Xil_Out32(I2C_BASEADDR + I2C_REG_CTRL, 0U);
    usleep(wait_us);
}

static void I2C_Start(void)
{
    I2C_PulseCtrl(I2C_CTRL_START, 40);
}

static void I2C_Stop(void)
{
    I2C_PulseCtrl(I2C_CTRL_STOP, 40);
}

static int I2C_WriteRaw(uint8_t data)
{
    Xil_Out32(I2C_BASEADDR + I2C_REG_TX, data);
    I2C_PulseCtrl(I2C_CTRL_WRITE, 140);
    return I2C_IsAck();
}

static uint8_t I2C_ReadRaw(void)
{
    I2C_PulseCtrl(I2C_CTRL_READ | I2C_CTRL_NACK, 140);
    return I2C_GetRxData();
}

static int I2C_WriteByte(uint8_t slave_addr, uint8_t data)
{
    int ack_addr;
    int ack_data;

    I2C_Start();
    ack_addr = I2C_WriteRaw((uint8_t)((slave_addr << 1) | 0U));
    ack_data = I2C_WriteRaw(data);
    I2C_Stop();

    return ack_addr && ack_data;
}

static int I2C_ReadByte(uint8_t slave_addr, uint8_t *data)
{
    int ack_addr;

    I2C_Start();
    ack_addr = I2C_WriteRaw((uint8_t)((slave_addr << 1) | 1U));
    if (ack_addr) {
        *data = I2C_ReadRaw();
    }
    I2C_Stop();

    return ack_addr;
}

static void I2C_ClearAll(void)
{
    (void)I2C_WriteByte(I2C_SLV1_ADDR, 0x00U);
    (void)I2C_WriteByte(I2C_SLV2_ADDR, 0x00U);
}

static void PrintMenu(void)
{
    xil_printf("==============================\r\n");
    xil_printf("1: WRITE SLV1\r\n");
    xil_printf("2: WRITE SLV2\r\n");
    xil_printf("3: READ  SLV1\r\n");
    xil_printf("4: READ  SLV2\r\n");
    xil_printf("5: FND clear\r\n");
    xil_printf("==============================\r\n");
}

static void TestWrite(const char *name, uint8_t slave_addr)
{
    char c;
    int ok;

    xil_printf("%s write key: ", name);
    c = inbyte();
    xil_printf("%c\r\n", c);

    ok = I2C_WriteByte(slave_addr, (uint8_t)c);
    xil_printf("[WRITE] %s FND_data = '%c'(0x%02x)\r\n",
               name, c, (uint8_t)c);
}

static void TestRead(const char *name, uint8_t slave_addr)
{
    uint8_t data = 0x00U;
    int ok = I2C_ReadByte(slave_addr, &data);

    if (ok) {
        xil_printf("[READ] %s SW_data = 0x%02x\r\n", name, data);
    } else {
        xil_printf("[READ] %s SW_data = NACK\r\n", name);
    }
}

int main(void)
{
    char c;

    I2C_ClearAll();
    PrintMenu();

    while (1) {
        c = inbyte();

        if (c == '1') {
            TestWrite("SLV1", I2C_SLV1_ADDR);
        } else if (c == '2') {
            TestWrite("SLV2", I2C_SLV2_ADDR);
        } else if (c == '3') {
            TestRead("SLV1", I2C_SLV1_ADDR);
        } else if (c == '4') {
            TestRead("SLV2", I2C_SLV2_ADDR);
        } else if (c == '5') {
            I2C_ClearAll();
            xil_printf("CLEAR 7-Segment => [0 0 0 0]\r\n");
        } else {
            PrintMenu();
        }
    }

    return 0;
}
