# Tilt-responsive FPGA sand hourglass

Verilog·Vivado·KiCad로 만드는 기울기 반응 모래시계입니다. 현재 범위는 **Cmod A7-35T, 디스플레이 한 면, USB 전원**입니다. 네 면·배터리·충전·소형 내장은 이후 단계입니다.

사용자는 제품 동작과 시각화를 정했고, 이후 코드 구현을 AI에 맡기고 작동 원리 중심으로 검토하고 있습니다. 사용자 직접 작성·공동 실습·AI 구현의 구분은 [기여 기록](CONTRIBUTIONS.md)에 남깁니다.

**2026-12-19 정정:** 받은 원본 LCD PDF는 **30핀 SPI/MCU**형으로, 이전 판매자 채팅의 40핀·18RGB 설명과 다릅니다. 문서 내부에도 IC·전압·백라이트 모순이 있어 납품 옵션 확인이 필요합니다. 기존 RGB top을 이 패널용으로 사용하지 않습니다. [원본 확인과 업체 문의 초안](docs/panel-hd338003c30.md).

## 구현 상태

- `xc7a35tcpg236-1`, 12MHz 기준, 36×128 BRAM 모래와 중앙 2칸 통로.
- 시간별 보정 전달, 기울기 반응, 1·3·5분 설정, 뒤집기 시작·취소, 눕힘 정지·세움 재개.
- QMI8658C Rev 0.9 기준 I2C, 가속도 필터·자세 판정·단절 감지. 실제 모듈은 구매 전이며 자이로 각도 융합은 사용하지 않습니다.
- 두 버퍼의 화면 복사본과 180×640 RGB565 ready/valid 픽셀, 단색 모래·남은 시간.
- 새 MCU16 쓰기 버스와 프레임 packetizer. 전체 화면 두 장·가상 prefix·대기·오류 차단을 검사했습니다.

**실물 패널 구동은 아직 완료되지 않았습니다.** MCU 전송부에는 실제 초기화·주소창·RAM 쓰기 명령을 넣지 않았고, 전압·소켓·백라이트·핀 제약도 미확정입니다. 기본 설정은 전송 차단입니다. 타이머/모래/센서 코어와 전송부는 각각 검증했으며 자동 초기화까지 연결된 실제 제품 top은 남아 있습니다.

## 실행

프로젝트를 열고 Vivado Tcl Console에서:

```tcl
source C:/FPGAProjects/led-hourglass/scripts/add_hourglass_system.tcl
```

Run Behavioral Simulation → Run All. 시뮬레이션 top은 `tb_hourglass_system`, 설계 top은 패널 독립 코어 `hourglass_sensor_top`입니다. 실제 패널 다운로드용 pin-mapped top이 아닙니다.

새 MCU 전송 시험은 각각 `scripts/add_lcd_mcu8080_write.tcl`, `scripts/add_lcd_mcu_frame.tcl`로 등록합니다. 새 checkout은 프로젝트가 없는 세션에서 `scripts/create_project.tcl`을 실행하면 `build/vivado/led_hourglass/led_hourglass.xpr`가 생성됩니다.

Icarus Verilog와 PowerShell:

```powershell
pwsh -File scripts/run_tests.ps1
pwsh -File scripts/run_tests.ps1 -Test tb_lcd_mcu8080_write,tb_lcd_mcu_frame
```

35개 테스트벤치가 등록되어 있습니다. 변경별 실제 실행 범위는 [검증 기록](docs/validation.md)에 구분합니다. 로그는 `.local/test-results`에 기록합니다. 코어의 스트림 모드 합성은 `scripts/check_system_synthesis.tcl`로 재현합니다.

## 데이터 흐름

```text
QMI8658C → I2C → 가속도 자세 판정 → 제품 FSM
                                   ↓
                        시간 목표·보정 전달·중력 모래
                                   ↓
                           두 버퍼의 화면 복사본
                                   ↓
                      180×640 RGB565 ready/valid 스트림
                                   ↓
                    공급받을 초기화·화면 시작 명령 [미확정]
                                   ↓
                       MCU16 프레임·쓰기 전송부 [별도 검증]
```

기존 `hourglass_rgb_top`과 래스터 시험은 이전 설명을 재현하는 실험으로 남겼습니다. 원본 PDF에 맞는 경로가 아닙니다. MCU 전송의 기본 이론 상한은 12MHz에서 약 26fps이며 실제 갱신율·RGB565 지원은 아직 실물 확인 전입니다.

## 자료

- [완료 범위·작동 원리 요약](docs/system-briefing.md)
- [센서·제어·화면 통합](docs/system-integration.md)
- [LCD 원본·미확정 사항·업체 문의](docs/panel-hd338003c30.md)
- [시간별 전달 알고리즘](docs/timed-sand-transfer.md)
- [검증 기록](docs/validation.md), [부품과 선택 이유](docs/parts.md)
- [사용자와 AI 기여](CONTRIBUTIONS.md), [학습](docs/learning.md), [개발 순서](docs/development-log.md)

최초 Git 이력은 2026-12-12에 실제 파일·백업을 단계별 정리한 것으로 날짜를 소급하지 않았습니다. 기존 학습 모듈은 비교·회귀용으로 보존합니다.
