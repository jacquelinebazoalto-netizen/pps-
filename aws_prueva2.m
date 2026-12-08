#define TINY_GSM_MODEM_SIM7600

#include <Arduino.h>
#include <HardwareSerial.h>
#include <TinyGsmClient.h>

// =============================================================
// ESP32-C3 SUPERMINI + A7670SA + DYP-A19 + AWS IoT Core (MQTT)
// Conserva la logica del proyecto: alerta si distancia > 1400 mm.
// Alerta activa: publica distancia y voltaje cada 16 segundos.
// =============================================================

// --- PINES ESP32-C3 SUPERMINI ---
#define MODEM_POWER_PIN   4
#define SENSOR_POWER_PIN  10
#define SENSOR_RX         20
#define SENSOR_TX         21
#define MODEM_TX          0
#define MODEM_RX          1
#define PIN_FUENTE        3

// --- TIEMPOS Y UMBRAL ---
#define UMBRAL_DISTANCIA  1400
#define TIEMPO_LECTURA_MS 30000UL
#define TIME_TO_SLEEP     10
#define uS_TO_S_FACTOR    1000000ULL
#define SEND_INTERVAL_MS  16000UL

// --- DIVISOR DE TENSION ---
const float R1 = 20000.0;
const float R2 = 30000.0;
const float FACTOR_DIVISOR = (R1 + R2) / R2;

// --- CLARO / AWS ---
const char APN[] = "igprs.claro.com.ar";
const char APN_USER[] = "";
const char APN_PASS[] = "";
const char AWS_ENDPOINT[] = "a1ycblwk8mm1bk-ats.iot.us-east-1.amazonaws.com";
const uint16_t AWS_PORT = 8883;
const char MQTT_CLIENT_ID[] = "esp32_prueba";
const char MQTT_TOPIC[] = "prueba/esp32";

// --- CERTIFICADOS AWS ---
const char AWS_ROOT_CA[] = R"PEM(-----BEGIN CERTIFICATE-----
MIIDQTCCAimgAwIBAgITBmyfz5m/jAo54vB4ikPmljZbyjANBgkqhkiG9w0BAQsF
ADA5MQswCQYDVQQGEwJVUzEPMA0GA1UEChMGQW1hem9uMRkwFwYDVQQDExBBbWF6
b24gUm9vdCBDQSAxMB4XDTE1MDUyNjAwMDAwMFoXDTM4MDExNzAwMDAwMFowOTEL
MAkGA1UEBhMCVVMxDzANBgNVBAoTBkFtYXpvbjEZMBcGA1UEAxMQQW1hem9uIFJv
b3QgQ0EgMTCCASIwDQYJKoZIhvcNAQEBBQADggEPADCCAQoCggEBALJ4gHHKeNXj
ca9HgFB0fW7Y14h29Jlo91ghYPl0hAEvrAIthtOgQ3pOsqTQNroBvo3bSMgHFzZM
9O6II8c+6zf1tRn4SWiw3te5djgdYZ6k/oI2peVKVuRF4fn9tBb6dNqcmzU5L/qw
IFAGbHrQgLKm+a/sRxmPUDgH3KKHOVj4utWp+UhnMJbulHheb4mjUcAwhmahRWa6
VOujw5H5SNz/0egwLX0tdHA114gk957EWW67c4cX8jJGKLhD+rcdqsq08p8kDi1L
93FcXmn/6pUCyziKrlA4b9v7LWIbxcceVOF34GfID5yHI9Y/QCB/IIDEgEw+OyQm
jgSubJrIqg0CAwEAAaNCMEAwDwYDVR0TAQH/BAUwAwEB/zAOBgNVHQ8BAf8EBAMC
AYYwHQYDVR0OBBYEFIQYzIU07LwMlJQuCFmcx7IQTgoIMA0GCSqGSIb3DQEBCwUA
A4IBAQCY8jdaQZChGsV2USggNiMOruYou6r4lK5IpDB/G/wkjUu0yKGX9rbxenDI
U5PMCCjjmCXPI6T53iHTfIUJrU6adTrCC2qJeHZERxhlbI1Bjjt/msv0tadQ1wUs
N+gDS63pYaACbvXy8MWy7Vu33PqUXHeeE6V/Uq2V8viTO96LXFvKWlJbYK8U90vv
o/ufQJVtMVT8QtPHRh8jrdkPSHCa2XV4cdFyQzR1bldZwgJcJmApzyMZFo6IQ6XU
5MsI+yMRQ+hDKXJioaldXgjUkK642M4UwtBV8ob2xJNDd2ZhwLnoQdeXeGADbkpy
rqXRfboQnoZsG4q5WTP468SQvvG5
-----END CERTIFICATE-----)PEM";

const char AWS_DEVICE_CERT[] = R"PEM(-----BEGIN CERTIFICATE-----
MIIDWTCCAkGgAwIBAgIUdRk70RV/Qhe0tCeqY1u96IlqG+YwDQYJKoZIhvcNAQEL
BQAwTTFLMEkGA1UECwxCQW1hem9uIFdlYiBTZXJ2aWNlcyBPPUFtYXpvbi5jb20g
SW5jLiBMPVNlYXR0bGUgU1Q9V2FzaGluZ3RvbiBDPVVTMB4XDTI2MTAwOTIzMTc1
MloXDTQ5MTIzMTIzNTk1OVowHjEcMBoGA1UEAwwTQVdTIElvVCBDZXJ0aWZpY2F0
ZTCCASIwDQYJKoZIhvcNAQEBBQADggEPADCCAQoCggEBAK2vyMyYQZq9sP3EC5zG
hR4nrFXaE5TvSkXjgGralDFuq2cYSlOUuPsolwjEhXUSjzKvIDOycADxjBN7oY
ct3kkeO2k7hOlvycn7Gwvj9ieurQl8CplmXmxaYsfUBPg3gCq00UA7iQlGB1Sp4x
4WQvsvK/1QyeHX4QeA4sy4gszht6h8q9DG1hBMd8zoB2wCvmdu3qDovh/7oN31Qw
s3jyct64In7Va90Jq5w0L/RFo8RZWlVJ+NPpAWDUw3lF5qFmeG2+CresUXqaPxoy
gqifvLvkRVn7oIWV06Mq8ctynzc7BW21zCKe+/H4WaiYG8yjOThPEc/5UbxaXZSR
b3sCAwEAAaNgMF4wHwYDVR0jBBgwFoAU/WVYQEFUYmBdQMSTgEXwYjB6/3EwHQYD
VR0OBBYEFBrdT7fMeTaN3Y8wacn8+2oXWyVmMAwGA1UdEwEB/wQCMAAwDgYDVR0P
AQH/BAQDAgeAMA0GCSqGSIb3DQEBCwUAA4IBAQB2m87Xph2k2uUBI/ARMvE89wuR
5I133TrEUhdai5empC22K/A5+Y5Th9ouMW9cHD15V0UG9Mez1vgIHOZ/HgwTwETq
pbPftAc10H7ScmHJylLTyfoX7QkUAHrdjip0fG7mHb/Vth1QNTtG4tOznMjV8NHp
OsthbgmjZc050CefiRd787qPM0AAeq/1XTkHekZwiMsaKp4RZ2wG8ymX4POyJEVF
H+McLkAQ6X4kQbFw1XxE9x5Eq7xarEnvMaL96if7o8DbXOoIJuFs8Z/okkt92fcun
6Y90zcJmmwZopNDMqAnlchBZ5s4XUDEk+pcLAR77XYMDORYQBw8yKZxoeb9
-----END CERTIFICATE-----)PEM";

const char AWS_PRIVATE_KEY[] = R"PEM(-----BEGIN RSA PRIVATE KEY-----
MIIEpAIBAAKCAQEAra/IzJhBmr2w/cQLnMaFHiesVdoTlO9KReOAatqUMW6rZxhK
U5S4+yiXCMSFdRKPNVwq8gM7JwAPGME3uhhy3eSR47aTuE6W/JyfsbC+P2J66tCX
wKmWZebFpix9QE+DeAKrTRQDuJCUYHVKnjHhZC+y8r/VDJ4dfhB4DizLiCzOG3qH
yr0MbWEEx3zOgHbAK+Z27eoOi+H/ug3fVDCzePJy3rgiftVr3QmrnDQv9EWjxFla
VUn40+kBYNTDeUXmoWZ4bb4Kt6xRepo/GjKCqJ+8u+RFWfughZXToyrxy3KfNzsF
bbXMIp778fhZqJgbzKM5OE8Rz/lRvFpdlJFvewIDAQABAoIBAEiPXnDyzr2Jr85k
P4Gwgd5WLq3zHCklSr8lyvlY9X4tQNgiErMWN61diLN1/lcpeMCPD7XpWaXyZVwv
JEvPePVwTu510QK3emZwPFrsfp5WUwmUOUGY16ccoMfKYE0kqsTRQKVDzkYlyIb/
mTu7lPDY6IZ3U9cgmyuWT8GEP0dU2FVNfy6qk2DN3/+5d5QtPCFMOUTemxYeq+nc
FClotbxLAE9Pnh5zWiW7ImEQr4O4bsoVKJ+Qgf8BTzLVifOmI/uGIan+wKverTiK
9oDt5VR1anZEZpKdlMtruIXmvtkVMXHrkwQkumx4XUMz6Ga44j0LBaB8hcQWXCUs
IO4wcIkCgYEA1iAM3lcvraZHBwNC+aF/iAp0WGBCNVrongtlVE9NjH1c+sB9tm0m
W9LvH/8GC7gUHEIWgRkhRXISd9Az59vfRfkxmjcOXyyyLc7kEqkXMQbx4cRVLy4z
+Z82Q7hbvIjTXYF61MbNlUOLMcfWNUuIc4ZAtOEd2hTa7H1xJGmnsG8CgYEAz6c4
xcDEyeP0N9qYvi5oMfuJYJ8HkTAPYeIMHQvkT3NVsesVR2zE9vO3c1koHVSzb8q1
C7NmuZObQUbne2/FWU7+sOa1tEBgsRwSVqGOTjvuqZwwk3H9RY37EQAueHZDVsZk
24oZ9izfiwkueoxOIs0Sjo4+ufbwug6FYD0/37UCgYEAi7G1M4kl7eBBDm4uT7Xx
AcvwQ4fpKe35PMKqhOqH6VQQSPc0DMQA9n8SyokSZKrfU+A51leSwT++lLQcaPOl
In2EwtuQYL9EL2Z+nT37h1zEiUoRWQqHlh8sw9mO391UJ/jFLfPVQ8AhG4UIVxTE
HLpFlLwZQaHBgfAE1Ub9g7kCgYANVt6sxW9e0Mf1dpNtVCnZXCE9Fbo0t3OlhBHn
I8Zs3CnbHhDl37TfcFSOkmGjULeeLNVohQPKVBMbJGTmZw20aQCveIKfq6sKdZUv
/3zWxb7VInV0Y1QzzaUdOHfDwUUeI+yCteJpEATkN5jGwpCaZ7YTdkvNQnHAYgJr
ZkPeKQKBgQDEffXLpQC7H88TmrdtpIwdGhPeKQpAMMGszJS5eFEvK1gqWZK8dLYn
O13BeNraz7gh+HNE2uHkHUxSl/Vxnjba4CHN2ytD1nBZ9DVIOakQriiy0ZyYnrOY
ivSxzXKhfp4cxk0awrbSqiV7RjikSGeuPP+fTE4c1Vwc2fpi4Fxw4A==
-----END RSA PRIVATE KEY-----)PEM";

// --- UART Y OBJETOS ---
HardwareSerial SerialAT(1);
HardwareSerial SensorSerial(0);
TinyGsm modem(SerialAT);

// --- ESTADO DEL SISTEMA ---
bool alertaBloqueada = false;
bool modemEncendido = false;
bool mqttConectado = false;
unsigned long tiempoInicioCiclo = 0;
unsigned long ultimoEnvioAWS = 0;
int ultimaDistanciaValida = -1;

// =============================================================
// FUNCIONES AT PARA CERTIFICADOS Y MQTT
// =============================================================

String leerRespuestaAT(unsigned long timeoutMs, const char *esperar = nullptr) {
  String respuesta;
  unsigned long inicio = millis();

  while (millis() - inicio < timeoutMs) {
    while (SerialAT.available()) {
      char c = (char)SerialAT.read();
      respuesta += c;

      if (esperar && respuesta.indexOf(esperar) >= 0 && c == '\n') {
        return respuesta;
      }

      if (!esperar) {
        if (respuesta.indexOf("\r\nOK\r\n") >= 0 ||
            respuesta.endsWith("OK\r\n") ||
            respuesta.indexOf("\r\nERROR\r\n") >= 0) {
          return respuesta;
        }
      }
    }
    delay(2);
  }

  return respuesta;
}

String ejecutarAT(const String &comando, unsigned long timeoutMs = 5000) {
  while (SerialAT.available()) SerialAT.read();
  Serial.print("\n[AT] ");
  Serial.println(comando);
  SerialAT.print("AT");
  SerialAT.print(comando);
  SerialAT.print("\r\n");
  String r = leerRespuestaAT(timeoutMs);
  Serial.print("[RESPUESTA] ");
  Serial.println(r);
  return r;
}

bool esperarPrompt(unsigned long timeoutMs = 10000) {
  String r = leerRespuestaAT(timeoutMs, ">");
  if (r.indexOf('>') >= 0) return true;
  Serial.print("No se recibio prompt. Respuesta: ");
  Serial.println(r);
  return false;
}

bool esperarOK(unsigned long timeoutMs = 15000) {
  String r = leerRespuestaAT(timeoutMs, "OK");
  if (r.indexOf("OK") >= 0 && r.indexOf("ERROR") < 0) return true;
  Serial.print("No se recibio OK. Respuesta: ");
  Serial.println(r);
  return false;
}

bool descargarCertificadoNativo(const char *nombre, const char *contenido) {
  size_t longitud = strlen(contenido);
  while (SerialAT.available()) SerialAT.read();
  Serial.print("Cargando "); Serial.print(nombre);
  Serial.print(" ("); Serial.print(longitud); Serial.println(" bytes)");

  SerialAT.print("AT+CCERTDOWN=\"");
  SerialAT.print(nombre);
  SerialAT.print("\",");
  SerialAT.print(longitud);
  SerialAT.print("\r\n");

  if (!esperarPrompt(10000)) return false;
  SerialAT.write((const uint8_t *)contenido, longitud);
  if (!esperarOK(20000)) return false;
  Serial.println("Certificado cargado.");
  return true;
}

bool enviarDatoMQTT(const String &topic, const String &payload) {
  while (SerialAT.available()) SerialAT.read();
  SerialAT.print("AT+CMQTTTOPIC=0,");
  SerialAT.print(topic.length());
  SerialAT.print("\r\n");
  if (!esperarPrompt(10000)) return false;
  SerialAT.write((const uint8_t *)topic.c_str(), topic.length());
  if (!esperarOK(10000)) return false;

  while (SerialAT.available()) SerialAT.read();
  SerialAT.print("AT+CMQTTPAYLOAD=0,");
  SerialAT.print(payload.length());
  SerialAT.print("\r\n");
  if (!esperarPrompt(10000)) return false;
  SerialAT.write((const uint8_t *)payload.c_str(), payload.length());
  if (!esperarOK(10000)) return false;

  while (SerialAT.available()) SerialAT.read();
  SerialAT.print("AT+CMQTTPUB=0,0,60,0\r\n");
  String r = leerRespuestaAT(70000, "+CMQTTPUB:");
  Serial.print("Respuesta publicacion: ");
  Serial.println(r);
  if (r.indexOf("+CMQTTPUB: 0,0") >= 0) {
    Serial.println("PUBLICACION MQTT EXITOSA EN AWS");
    return true;
  }
  Serial.println("ERROR: AWS no confirmo la publicacion MQTT.");
  return false;
}

bool conectarAWS() {
  Serial.println("\n--- Cargando certificados en el A7670SA ---");
  bool caOK = descargarCertificadoNativo("ca.pem", AWS_ROOT_CA);
  bool certOK = descargarCertificadoNativo("cert.pem", AWS_DEVICE_CERT);
  bool keyOK = descargarCertificadoNativo("key.pem", AWS_PRIVATE_KEY);
  if (!caOK || !certOK || !keyOK) {
    Serial.println("ERROR: fallo la carga de uno o mas certificados.");
    return false;
  }

  Serial.println("\n--- Configurando SSL ---");
  ejecutarAT("+CSSLCFG=\"sslversion\",0,3");
  ejecutarAT("+CSSLCFG=\"authmode\",0,1");
  ejecutarAT("+CSSLCFG=\"cacert\",0,\"ca.pem\"");
  ejecutarAT("+CSSLCFG=\"clientcert\",0,\"cert.pem\"");
  ejecutarAT("+CSSLCFG=\"clientkey\",0,\"key.pem\"");
  ejecutarAT("+CSSLCFG=\"enableSNI\",0,1");

  Serial.println("\n--- Iniciando cliente MQTT ---");
  ejecutarAT("+CMQTTDISC=0,120", 3000);
  ejecutarAT("+CMQTTREL=0", 3000);
  ejecutarAT("+CMQTTSTOP", 5000);

  String r = ejecutarAT("+CMQTTSTART", 15000);
  if (r.indexOf("OK") < 0 && r.indexOf("+CMQTTSTART: 0") < 0) {
    Serial.println("ERROR al iniciar servicio MQTT.");
    return false;
  }

  r = ejecutarAT(String("+CMQTTACCQ=0,\"") + MQTT_CLIENT_ID + "\",1", 10000);
  if (r.indexOf("OK") < 0) {
    Serial.println("ERROR al adquirir cliente MQTT.");
    return false;
  }

  r = ejecutarAT("+CMQTTSSLCFG=0,0", 5000);
  if (r.indexOf("OK") < 0) {
    Serial.println("ERROR al asociar perfil SSL al cliente MQTT.");
    return false;
  }

  Serial.println("Conectando con AWS IoT Core...");
  while (SerialAT.available()) SerialAT.read();
  String comando = String("AT+CMQTTCONNECT=0,\"tcp://") + AWS_ENDPOINT + ":" + String(AWS_PORT) + "\",60,1\r\n";
  SerialAT.print(comando);
  String resp = leerRespuestaAT(70000, "+CMQTTCONNECT:");
  Serial.print("Respuesta conexion AWS: ");
  Serial.println(resp);
  if (resp.indexOf("+CMQTTCONNECT: 0,0") >= 0) {
    Serial.println("CONEXION MQTT CON AWS ESTABLECIDA.");
    return true;
  }
  Serial.println("ERROR: no se pudo conectar a AWS IoT Core.");
  return false;
}

// =============================================================
// SENSOR DYP-A19 Y VOLTAJE
// =============================================================

int leerDistanciaDYP() {
  while (SensorSerial.available() > 0) SensorSerial.read();
  SensorSerial.write(0x55);
  delay(50);
  uint8_t buffer[4];
  unsigned long inicio = millis();
  while (millis() - inicio < 400) {
    if (SensorSerial.available() >= 4) {
      if (SensorSerial.read() == 0xFF) {
        buffer[0] = 0xFF;
        buffer[1] = SensorSerial.read();
        buffer[2] = SensorSerial.read();
        buffer[3] = SensorSerial.read();
        uint8_t checksum = (buffer[0] + buffer[1] + buffer[2]) & 0xFF;
        if (checksum == buffer[3]) return (buffer[1] << 8) + buffer[2];
      }
    }
  }
  return -1;
}

float leerVoltajeFuente() {
  uint32_t suma = 0;
  const int muestras = 20;
  for (int i = 0; i < muestras; i++) {
    suma += analogReadMilliVolts(PIN_FUENTE);
    delay(2);
  }
  float promedioPin = ((float)suma / muestras) / 1000.0;
  return promedioPin * FACTOR_DIVISOR;
}

// =============================================================
// INICIALIZACION DEL MODEM, CLARO Y AWS
// =============================================================

bool encenderYConectarModem() {
  SerialAT.begin(115200, SERIAL_8N1, MODEM_RX, MODEM_TX);
  delay(1000);

  bool modemOK = false;
  for (int i = 0; i < 5; i++) {
    if (modem.init()) { modemOK = true; break; }
    Serial.println("Esperando respuesta AT del A7670SA...");
    delay(1000);
  }
  if (!modemOK) {
    Serial.println("ERROR: el modem no responde por UART.");
    return false;
  }
  Serial.println("Comunicacion AT con el modem: OK");

  modem.sendAT("+CSCLK=0");
  modem.waitResponse(3000L);

  Serial.println("Registrando en red Claro...");
  if (!modem.waitForNetwork(30000L)) {
    Serial.println("ERROR: no se pudo registrar en la red celular.");
    return false;
  }
  Serial.println("Registro en red celular: OK");

  Serial.println("Conectando APN de Claro...");
  if (!modem.gprsConnect(APN, APN_USER, APN_PASS)) {
    Serial.println("ERROR: no se pudo establecer GPRS.");
    return false;
  }
  Serial.println("Conexion GPRS: OK");

  ejecutarAT("+CSQ", 3000);
  ejecutarAT("+CPSI?", 3000);
  ejecutarAT("+CGPADDR", 3000);

  Serial.println("Consultando fecha y hora del modem...");
  ejecutarAT("+CTZU=1", 3000);
  ejecutarAT("+CCLK?", 3000);

  return conectarAWS();
}

// =============================================================
// SETUP
// =============================================================

void setup() {
  Serial.begin(115200);
  delay(1000);
  Serial.println();
  Serial.println("===============================================");
  Serial.println(" ESP32-C3 + A7670SA + DYP-A19 + AWS IoT MQTT");
  Serial.println("===============================================");

  analogReadResolution(12);
  analogSetPinAttenuation(PIN_FUENTE, ADC_11db);

  pinMode(MODEM_POWER_PIN, OUTPUT);
  digitalWrite(MODEM_POWER_PIN, LOW);

  pinMode(SENSOR_POWER_PIN, OUTPUT);
  digitalWrite(SENSOR_POWER_PIN, HIGH);

  SensorSerial.begin(9600, SERIAL_8N1, SENSOR_RX, SENSOR_TX);
  delay(1500);
  tiempoInicioCiclo = millis();

  Serial.println("Sensor inicializado. Modem apagado.");
  Serial.println("Iniciando muestreo...");
}

// =============================================================
// LOOP
// =============================================================

void loop() {
  int distancia = leerDistanciaDYP();

  if (distancia > 0) {
    ultimaDistanciaValida = distancia;
    Serial.print("Distancia: ");
    Serial.print(ultimaDistanciaValida);
    Serial.print(" mm");

    if (ultimaDistanciaValida > UMBRAL_DISTANCIA && !alertaBloqueada) {
      Serial.println("\nALERTA: distancia superior a 1400 mm.");
      alertaBloqueada = true;
    }

    if (alertaBloqueada) Serial.println(" -> ALERTA ACTIVA / AWS MQTT");
    else Serial.println(" -> ESTADO OK / MODEM APAGADO");
  } else {
    Serial.println("Buscando senal del sensor...");
  }

  if (alertaBloqueada && !modemEncendido) {
    Serial.println("Encendiendo modem A7670SA...");
    digitalWrite(MODEM_POWER_PIN, HIGH);
    delay(3000);

    if (encenderYConectarModem()) {
      modemEncendido = true;
      mqttConectado = true;
      ultimoEnvioAWS = millis() - SEND_INTERVAL_MS;
    } else {
      Serial.println("ERROR: no se pudo iniciar el modem o conectar AWS. Se reintentara en 15 s.");
      delay(15000);
    }
  }

  if (alertaBloqueada && modemEncendido && mqttConectado &&
      millis() - ultimoEnvioAWS >= SEND_INTERVAL_MS) {
    if (ultimaDistanciaValida > 0) {
      if (!modem.isGprsConnected()) {
        Serial.println("GPRS desconectado. Intentando reconectar...");
        if (!modem.gprsConnect(APN, APN_USER, APN_PASS)) {
          Serial.println("No se pudo reconectar GPRS.");
          ultimoEnvioAWS = millis();
          delay(200);
          return;
        }
      }

      float voltaje = leerVoltajeFuente();
      int csq = modem.getSignalQuality();
      String payload = String("{\"distancia_mm\":") + String(ultimaDistanciaValida) +
                       ",\"voltaje_v\":" + String(voltaje, 2) +
                       ",\"csq\":" + String(csq) + "}";

      Serial.println("\nPublicando telemetria en AWS:");
      Serial.println(payload);
      if (!enviarDatoMQTT(MQTT_TOPIC, payload)) {
        Serial.println("La publicacion fallo. Se intentara nuevamente en el proximo ciclo.");
      }
      ultimoEnvioAWS = millis();
    }
  }

  if (millis() - tiempoInicioCiclo >= TIEMPO_LECTURA_MS && !alertaBloqueada) {
    Serial.println("30 s sin alerta. Apagando sensor y entrando en Deep Sleep.");
    digitalWrite(MODEM_POWER_PIN, LOW);
    digitalWrite(SENSOR_POWER_PIN, LOW);
    Serial.flush();
    esp_sleep_enable_timer_wakeup((uint64_t)TIME_TO_SLEEP * uS_TO_S_FACTOR);
    esp_deep_sleep_start();
  }

  delay(200);
}
