# 모래 목표량 전용 시간 기준 연결

이 문서는 독립 시간 기준 연결의 기록입니다. 현재 기본 timed scene은 메모리 중재와 시간 갱신을 같은 30Hz 구간으로 묶습니다. [현재 구현](timed-sand-transfer.md)을 참고하세요.

2026-12-16. 구현·테스트·문서는 AI 작성. 사용자 코드 검토는 이후 진행합니다.

`sand_budget_clock`은 기존 `second_tick` 인스턴스 하나와 `sand_budget`을 연결합니다. 파일 이름이 `second_tick`이어도 매개변수에 따라 다른 주기의 펄스를 만들 수 있습니다.

```text
12MHz clk ── second_tick(400,000회) ── update_tick ── sand_budget
                         ↑                              ↓
                 start/clear/enable                target_grains
```

모든 레지스터는 같은 `clk`로 동작합니다. `update_tick`은 약 0.0333초마다 발생하는 한 클럭 길이의 허용 신호이며, 별도 클럭이 아닙니다. 타이머의 1Hz와 애니메이션의 30Hz 카운터도 별도로 유지합니다. 애니메이션은 일시정지 중에도 움직여야 하므로 모래 목표량의 시간 기준을 공유하지 않습니다.

## 입력과 동작

- `start_event`: 새 설정 시간을 저장하고 주기 카운터를 0으로 정렬합니다. 시작 엣지부터 첫 갱신까지 400,000개의 진행 클럭을 셉니다.
- `enable`: 0이면 시간 기준 카운터를 현재 값에서 멈춥니다. 1로 돌아오면 남은 카운트부터 계속합니다. 이미 받아들인 목표량 계산은 마무리합니다.
- `clear`: 취소 시 카운터·목표량·진행 여부를 지웁니다. 타이머가 IDLE이라는 이유만으로 켜면 완료 목표량도 사라지므로 그렇게 연결하지 않습니다.
- `set_seconds`: 시작할 때 저장합니다. 진행 중 외부 값 변경은 현재 계산 길이에 영향을 주지 않습니다.
- `rst`: 동기 초기화입니다.

출력 `busy`는 한 갱신 계산 중이라는 뜻이고, `done`은 전체 논리 목표 계산 완료를 다음 시작·취소·리셋까지 유지합니다. 완료 후 추가 시간 펄스는 생성하지 않습니다. `target_grains`는 통과 허용 목표량이며 실제 통과한 수가 아닙니다.

이 모듈의 `active`는 시작 전과 완료 후 시간 신호를 차단하는 진행 표시입니다. 내부 `sand_budget.active`는 계산 모듈 자체의 진행 여부를 관리합니다.

## 타이머와 연결하는 조건

현재 테스트벤치에서 기존 `hourglass_timer`와 아래 조건으로 함께 구동합니다. 실제 화면 상위 모듈에 연결한 단계는 아직 아닙니다.

```verilog
start_event = (state == IDLE) && flip_event;
clear = ((state == RUNNING) || (state == PAUSED)) && flip_event;
enable = (state == RUNNING) && !pause_req && !flip_event
         && (remaining_seconds != 0);
```

타이머는 초당 1회, 목표량은 초당 30회 갱신하되 같은 시작·일시정지 조건을 사용합니다. 기본 설정은 타이머 주기 12,000,000클럭 = 목표량 주기 400,000클럭 × 30입니다. 마지막 갱신과 타이머의 0초 도달이 같은 엣지에 발생하고, 이후 enable이 0이어도 마지막 계산은 끝납니다.

시험용으로 주기를 바꿀 때도 이 비율을 유지해야 합니다. 또 다음 펄스까지 계산이 끝나도록 주기를 충분히 길게 잡아야 합니다. `busy`로 주기 카운터를 멈추면 논리 시간이 늦어지므로 그런 연결은 하지 않았습니다. 기본 1,400알·최소 양수 설정 1초에서는 갱신 한 번의 계산이 최대 약 49클럭으로, 400,000클럭보다 짧습니다.

## 검증과 실행

`tb_sand_budget_clock`은 1초를 240클럭, 목표량 갱신을 8클럭, 모래를 12알로 줄여 빠르게 검사합니다. 이는 제품 설정값 변경이 아닙니다. 시작 전 차단, 첫 펄스 지연, 주기 중간 pause/resume, 시작 때 설정 저장, 타이머 0초와 최종 목표 계산, 완료 유지, 재시작, 펄스 경계 취소, 취소 후 새 세션, reset을 검사합니다.

Icarus Verilog 및 Vivado Simulator에서 통과했습니다. 기존 `tb_sand_budget`은 별도로 실제 1,400알·30Hz의 산술을 검사합니다. 실제 LCD 출력·통로 제어·하드웨어 검증은 남아 있습니다.

```powershell
pwsh -File scripts/run_tests.ps1 -Test tb_sand_budget_clock
```

Vivado 프로젝트를 연 뒤 Tcl Console:

```tcl
source C:/FPGAProjects/led-hourglass/scripts/add_sand_budget_clock.tcl
```

등록 후 Run Behavioral Simulation을 실행하면 됩니다. 이 스크립트는 테스트벤치 top을 바꾸며, 실제 화면 설계 top은 유지합니다.
