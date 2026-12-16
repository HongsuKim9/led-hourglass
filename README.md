# Tilt-responsive FPGA sand hourglass

Verilog·Vivado·KiCad를 배우기 위한 개인 학습 프로젝트입니다. 좁고 긴 화면에서 모래가 떨어지고, 기울이면 중력 방향에 반응하는 전자 모래시계를 목표로 합니다.

**사용자가 제품 사양과 학습 방향을 정하고, AI의 코드 생성·검토·검증 도움을 받아 진행한 프로젝트입니다.** 사용자 직접 작성, 공동 실습, AI 구현·설명 검토를 [기여 기록](CONTRIBUTIONS.md)에 구분했습니다. 이해 확인은 대화에서 확인된 범위로 기록하고, 직접 수정해 확인할 실습도 함께 남겼습니다.

## 현재 범위

- 목표 FPGA: Digilent Cmod A7-35T / `xc7a35tcpg236-1`, 기준 클럭 12 MHz.
- 목표 LCD 후보: 3.38인치 180×640, AXS15231B 상품. 정확한 옵션·FPC·전원·초기화 자료 확인은 남아 있습니다.
- 모래 계산 격자: **36×128**, 계획한 표시 배율은 한 칸당 **5×5픽셀**입니다. LCD 출력 회로는 아직 없습니다.
- 위아래 직사각형 공간과 가운데 좁은 통로, BRAM에 칸별 모래 상태 저장.
- 부호 있는 `gx`, `gy`의 입력을 이동 빈도로 바꾸어 격자에서 이동합니다. 현재 값은 테스트벤치가 공급하며, 실제 IMU는 연결하지 않았습니다.
- 리셋 후 위쪽 공간에 모래 1,400알을 자동 배치하고 자유 낙하를 시작하는 **모래 화면 하위 시스템**까지 구현했습니다.
- 타이머·버튼 제어는 별도 모듈로 검증했지만 모래 화면과는 아직 연결하지 않았습니다.

첫 실물은 **한 면·USB 전원**을 목표로 합니다. 네 면, 배터리 충전, 잔량 표시, 작은 케이스는 후속 범위입니다. 실제 부품 내장 가능성이 확정된 프로젝트가 아닙니다.

## 지금 실행할 수 있는 것

### Icarus Verilog 테스트

Icarus Verilog의 `iverilog`, `vvp`와 PowerShell 7이 필요합니다. 저장소 루트에서:

```powershell
pwsh -File scripts/run_tests.ps1
```

Windows에서는 PATH에 없더라도 `C:/iverilog/bin` 설치 경로를 검사합니다. 실행 파일 경로를 직접 지정할 수도 있습니다.

```powershell
pwsh -File scripts/run_tests.ps1 -Test tb_gravity_step,tb_sand_tilt
```

로그는 Git에 올리지 않는 `.local/test-results`에 생성합니다. 자세한 검증 범위는 [검증 기록](docs/validation.md)을 확인하세요.

### Vivado 프로젝트 생성

기존 `.xpr`와 생성 결과는 업로드하지 않습니다. 저장소 루트에서 다음 명령으로 프로젝트를 재생성할 수 있습니다.

```text
vivado -mode batch -source scripts/create_project.tcl
```

생성 위치는 `build/vivado/led_hourglass/led_hourglass.xpr`이며, 설계 top은 `hourglass_scene`, 시뮬레이션 top은 `tb_hourglass_scene`입니다. GUI에서 프로젝트를 연 뒤 **Run Behavioral Simulation → Run All**로 실행합니다.

이미 원래 위치의 프로젝트를 사용 중이면 Tcl Console에서 다음 스크립트를 source해도 됩니다. 경로는 복제한 저장소 위치에 맞춥니다.

```tcl
source scripts/add_hourglass_scene.tcl
```

등록 스크립트는 열려 있는 시뮬레이션을 종료하고 필요한 파일을 등록합니다. 원래 프로젝트 위치와 재생성한 `build` 위치를 모두 지원합니다. 임의의 다른 프로젝트에는 등록하지 않습니다.

**현재 보드용 핀 제약·LCD·IMU 연결·보드 전체 top이 없습니다.** 시뮬레이션이나 OOC 합성 통과가 실제 보드 동작 또는 비트스트림 완성을 뜻하지 않습니다. 클럭 XDC는 타이밍 기준만 제공합니다.

## 현재 구조

```text
hourglass_scene
├─ sand_seed             초기 모래 배치 쓰기
└─ sand_animation
   ├─ second_tick        프레임 요청 주기 생성
   ├─ gravity_step
   │  └─ gravity_vector  부호 있는 중력 성분 처리
   └─ sand_grid_bram      방향별 검사·이동 FSM
      ├─ sand_bram       모래 비트 저장
      └─ hourglass_mask  읽기/쓰기 주소의 벽 여부 판단

hourglass_buttons        별도 검증한 타이머/버튼 하위 시스템
└─ hourglass_control → hourglass_timer → timer_core + second_tick
```

`second_tick`을 인스턴스화할 때 설정한 매개변수에 따라 타이머는 1초, 프레임 요청은 약 33.3ms 주기를 사용합니다. 각 인스턴스는 독립된 카운터입니다.

## 남은 작업

1. 설정 시간과 중앙 통로의 모래 통과량 연결, pause/reset 동작 통합.
   - [30Hz 누적 목표량](docs/timer-sand-budget.md)과 [중앙 통로 제한](docs/sand-neck-quota.md)을 테스트벤치에서 연결·검증했습니다. 실제 scene의 초기 배치·pause/reset·종료 처리를 묶는 상위 연결은 남아 있습니다.
2. IMU 통신과 자세 판정·히스테리시스·유지 시간 처리.
3. LCD 사양 확정, 픽셀 생성·전송, 메모리 읽기 중재.
4. 보드 핀·전압·리셋·타이밍 제약과 실제 하드웨어 검증.
5. 이후 KiCad 테스트 PCB, 실물 조립, 네 면·배터리 확장.

## 진행 과정과 공개 기록

- [사용자와 AI의 기여 구분](CONTRIBUTIONS.md)
- [학습 기록: 설명을 검토한 범위와 아직 연습하지 않은 것](docs/learning.md)
- [개발 순서와 커밋 구성](docs/development-log.md)
- [검증 방법과 과거 합성 수치](docs/validation.md)
- [부품 선택과 선택 이유](docs/parts.md)

최초 Git 이력은 2026-12-12에 기존 파일과 남아 있는 실제 백업을 개발 단계별로 정리하여 만들었습니다. 커밋 시각은 정리 시각입니다. 당시 커밋을 했던 것처럼 날짜를 소급하지 않았으며, 초창기 모든 수정본이 보존되어 있는 것도 아닙니다.
