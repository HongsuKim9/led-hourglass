# Tilt-responsive FPGA sand hourglass

Verilog·Vivado·KiCad로 만드는 기울기 반응 모래시계 프로젝트입니다. 현재 제작 범위는 **Cmod A7-35T, 디스플레이 한 면, USB 전원**입니다. 네 면·배터리·충전·소형 내장은 이후 범위입니다.

사용자가 제품 동작과 시각화 기준을 정했고 AI가 코드 작성·검증을 지원했습니다. 이후 구현을 AI에 위임하고 작동 원리 중심으로 검토하는 방식으로 진행했습니다. 사용자 직접 작성·공동 실습·AI 구현의 구분은 [기여 기록](CONTRIBUTIONS.md)에 남겼습니다.

**현재 상태와 동작 요약: [system-briefing.md](docs/system-briefing.md).**

## 구현 범위

- Cmod A7-35T / `xc7a35tcpg236-1` 대상. 현재 제어 기준 클럭은 12MHz입니다.
- 36×128 BRAM 모래 격자, 중앙 2칸 목, 시간별 보정 전달과 기울기 반응.
- 시간 설정 1·3·5분, 뒤집기 시작·취소, 눕힘 정지·세움 재개, 완료 상태.
- QMI8658C Rev 0.9 기준 I2C 초기화·6축 묶음 읽기·오류 재시도. 실제 후보 모듈은 구매 전입니다.
- 가속도 필터·안정 자세·각도 히스테리시스·데이터 단절 감지. 자이로 각도 융합은 사용하지 않습니다.
- 두 화면 버퍼, 5×5 확대의 180×640 단색 픽셀, 시간 숫자와 전달 표시.
- 판매자가 확인한 HD338003C30의 **3SPI 명령 + 18RGB 픽셀** 방식에 맞춘 전송 경계.

**실물 완성·패널 구동 확인 상태가 아닙니다.** LCD 전압, 초기화 시퀀스, 신호 극성, 최종 PCLK와 전원 도면을 엔지니어링에 확인 중입니다. 물리 출력은 기본 비활성화이며, 핀·전압·실제 클럭 생성·배선·보드 다운로드를 완료하지 않았습니다. [판매자 확인 기록](docs/panel-hd338003c30.md)을 참고하세요.

## 실행

Vivado 프로젝트를 열고 Tcl Console에서:

```tcl
source C:/FPGAProjects/led-hourglass/scripts/add_hourglass_system.tcl
```

Run Behavioral Simulation → Run All. 시뮬레이션 top은 `tb_hourglass_system`, 설계 top은 `hourglass_rgb_top`입니다. 테스트는 가상 센서 입력으로 동작하며 실물 패널에는 출력하지 않습니다.

새 checkout에서 프로젝트를 만들려면 fresh Vivado batch 세션 또는 열린 프로젝트가 없는 Tcl Console에서 `scripts/create_project.tcl`을 실행합니다. 생성 위치는 `build/vivado/led_hourglass/led_hourglass.xpr`입니다. 등록 스크립트는 원래 프로젝트 위치도 지원하고 시뮬레이션을 닫은 뒤 파일과 top을 등록합니다.

Icarus Verilog와 PowerShell 7:

```powershell
pwsh -File scripts/run_tests.ps1
pwsh -File scripts/run_tests.ps1 -Test tb_hourglass_system
```

33개 테스트벤치가 등록되어 있습니다. 로그는 `.local/test-results`에 기록합니다. 모든 테스트를 매 수정마다 전부 실행했다고 주장하지 않으며 변경별 수행 범위는 [검증 기록](docs/validation.md)에 구분합니다. 실제 합성 결과는 `scripts/check_system_synthesis.tcl`로 재현합니다.

## 현재 구조

```text
QMI8658C → I2C → 가속도 자세 판정 → 제품 상태 제어
                                     ↓
                        시간 목표·보정 전달·중력 모래
                                     ↓
                           두 버퍼의 화면 복사본
                                     ↓
                         180×640 픽셀·시간 숫자
                                     ↓
                    RGB666 타이밍 + 외부 초기화 프로파일
```

RGB는 멈출 수 없는 고정 픽셀 클럭 방식이며 SPI 픽셀 스트림으로 대체하지 않습니다. 판매자의 시험용 230×656 타이밍에서 60Hz에는 9.0528MHz가 필요하므로 현재 12MHz를 그대로 쓰면 같은 프레임율이 아닙니다. 최종 클럭 생성과 프로파일은 패널 자료 확인 후 확정합니다.

초기화 로더에는 실제 패널 명령을 넣지 않았습니다. `PANEL_CONFIG_CONFIRMED=0`, `INIT_WORDS=0`이 기본값입니다. 값을 켜기만 해서 실물에 연결할 수 있는 프로젝트가 아닙니다.

## 자료

- [완료 범위·작동 원리·남은 항목 요약](docs/system-briefing.md)
- [센서·제어·화면 통합 세부 기록](docs/system-integration.md)
- [HD338003C30 FPC·타이밍·미확정 사항](docs/panel-hd338003c30.md)
- [시간별 전달 알고리즘](docs/timed-sand-transfer.md)
- [검증과 합성 결과](docs/validation.md)
- [부품 선정과 이유](docs/parts.md)
- [사용자와 AI 기여 구분](CONTRIBUTIONS.md)
- [학습 기록](docs/learning.md), [개발 순서](docs/development-log.md)

기존 자유 낙하 `hourglass_scene`, 순통과 한도 실험, 초기 타이머/버튼 예제는 비교·회귀용으로 보존했습니다. 최초 Git 이력은 2026-12-12에 현재 파일과 실제 백업을 개발 단계별로 정리한 것으로, 날짜를 소급하거나 모든 과거 수정본을 보존했다고 주장하지 않습니다.
