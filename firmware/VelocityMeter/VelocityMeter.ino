#include <Arduino.h>
#include <Shrike.h>

#define BITSTREAM "FPGA_bitstream_MCU.bin"
#define UART_RX 1
#define UART_TX 0

static const uint32_t UART_BAUD = 115200;
static const float DISTANCE_M = 0.02f;
static const uint8_t HEADER = 0xA5;
static const uint8_t PACKET_LENGTH = 6;

ShrikeFlash shrike;
uint8_t packet[PACKET_LENGTH];
uint8_t packetIndex = 0;

void printMeasurement(uint32_t elapsed_us) {
    Serial.println();
    Serial.println("PROJECTILE DETECTED");
    Serial.println("==============================");
    Serial.print("Elapsed time: ");
    Serial.print(elapsed_us);
    Serial.println(" us");
    Serial.print("Distance: ");
    Serial.print(DISTANCE_M * 100.0f, 2);
    Serial.println(" cm");

    if (elapsed_us != 0) {
        float time_s = elapsed_us / 1000000.0f;
        float velocity = DISTANCE_M / time_s;
        Serial.print("Velocity: ");
        Serial.print(velocity, 2);
        Serial.println(" m/s");
        Serial.print("Velocity: ");
        Serial.print(velocity * 3.6f, 2);
        Serial.println(" km/h");
    } else {
        Serial.println("Invalid measurement: zero elapsed time.");
    }
    Serial.println("==============================");
}

void processByte(uint8_t value) {
    if (packetIndex == 0 && value != HEADER) return;
    packet[packetIndex++] = value;
    if (packetIndex < PACKET_LENGTH) return;
    packetIndex = 0;

    uint8_t checksum = 0;
    for (uint8_t i = 0; i < PACKET_LENGTH - 1; i++) {
        checksum ^= packet[i];
    }
    if (checksum != packet[PACKET_LENGTH - 1]) {
        Serial.println("Packet error: checksum mismatch.");
        return;
    }
    uint32_t elapsed_us = ((uint32_t)packet[1]) |
                          ((uint32_t)packet[2] << 8) |
                          ((uint32_t)packet[3] << 16) |
                          ((uint32_t)packet[4] << 24);
    printMeasurement(elapsed_us);
}

void setup() {
    Serial.begin(115200);
    delay(1500);
    Serial.println("SHRIKE LITE VELOCITY METER");
    Serial.println("Initializing Shrike...");
    shrike.begin();
    Serial.println("Loading FPGA bitstream...");
    shrike.flash(BITSTREAM);
    delay(200);
    Serial1.setRX(UART_RX);
    Serial1.setTX(UART_TX);
    Serial1.begin(UART_BAUD);
    packetIndex = 0;
    Serial.println("FPGA UART ready.");
    Serial.println("Waiting for projectile...");
}

void loop() {
    while (Serial1.available() > 0) {
        processByte((uint8_t)Serial1.read());
    }
}
