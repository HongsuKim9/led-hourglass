# 검증 기록과 한계

## 2026-12-12 공개 준비 검증

- 현재 소스의 테스트벤치 **17/17 통과**: Icarus Verilog 12.0 개발 버전, PowerShell 테스트 실행 스크립트 사용.
- 각 테스트의 종료 코드와 실행 결과는 [validation-results.json](validation-results.json)에 기록했습니다. 로그에 `ERROR`·`FATAL`·`FAIL` 행이 없는지도 확인했습니다.
- 공개용 복사본에서 Vivado **2026.1 BASIC**으로 프로젝트를 새로 생성했습니다.
- 설계·시뮬레이션 구문 검사와 `gravity_step`, `sand_tilt`, `hourglass_scene`의 등록 스크립트가 통과했습니다.
- 복원한 벽 추가 전 BRAM 단계와 프레임 주기 단계는 호환 테스트로 재실행해 통과했습니다. 중력 연결 전 벽 단계의 호환 테스트도 컴파일했습니다.
- 이번 공개 준비에서 새로 작성한 것은 문서·재현/등록/테스트 스크립트입니다. 현재 RTL과 테스트벤치의 동작 코드를 공개 작업을 위해 다시 설계하지 않았습니다.

## 현재 테스트 목록

| 테스트 | 확인하는 기능 |
| --- | --- |
| `tb_timer_core` | 타이머 FSM·카운트다운·pause/flip/reset 우선순위 |
| `tb_second_tick` | 매개변수로 정한 주기와 enable/clear |
| `tb_hourglass_timer` | 타이머·tick 연결 |
| `tb_time_setting` | 1분·3분·5분 설정 |
| `tb_hourglass_control` | 시간 설정과 타이머의 연결 |
| `tb_button_input` | 동기화·디바운싱·눌림 이벤트 |
| `tb_hourglass_buttons` | 버튼과 제어부 연결 |
| `tb_sand_grid` | 기존 레지스터 방식의 아래·대각선 이동 |
| `tb_sand_bram` | 4,608칸 읽기/쓰기·덮어쓰기·읽기 지연·동일 주소 충돌 |
| `tb_sand_grid_bram` | BRAM 이동 FSM의 아래 방향 기준 모델·초기화·busy·리셋 |
| `tb_sand_animation` | 주기 시작·편집 우선순위·계산 중 tick 건너뛰기 |
| `tb_sand_vessel` | 36×128 벽 모양과 96알의 통로 아래/위 왕복·개수 보존 |
| `tb_sand_directions` | 8개 이웃 방향과 이동 0·검사 순서·경계·프레임 방향 유지 |
| `tb_sand_tilt` | `gx`,`gy` 누적 이동량과 실제 BRAM 배치의 연결 |
| `tb_gravity_vector` | signed 절댓값·사분면·범위 끝값 |
| `tb_gravity_step` | 성분별 이동 빈도·작은 기울기·방향 반전·출력 펄스 |
| `tb_hourglass_scene` | 1,400알 자동 배치·벽 배제·자동 낙하·중간 리셋 |

테스트 목적에 따라 작은 격자를 사용하는 경우도 있습니다. 모든 테스트가 항상 36×128을 실행한다는 뜻은 아닙니다. 벽/왕복과 scene 테스트는 기본 36×128을 사용합니다.

## 이전 개발 중 측정한 합성 수치

대상은 `xc7a35tcpg236-1`, LUT 총 20,800개입니다. 아래는 개발 중 AI가 Vivado OOC 합성으로 얻은 기록이며 이번 공개 작업의 전체 보드 재합성 결과가 아닙니다.

| 측정 대상 | LUT | 사용률 | RAMB18 |
| --- | ---: | ---: | ---: |
| 기존 레지스터 모래 36×128 단독 | 17,154 | 82.47% | 0 |
| 기존 레지스터 모래 36×128 + 당시 제어 wrapper | 19,608 | 94.27% | 0 |
| 기존 레지스터 모래 32×128 + 당시 제어 wrapper | 17,202 | 82.70% | 0 |
| BRAM 아래 방향 모래 이동 회로 | 130 | 0.63% | 1 |
| 벽·주기 생성을 포함한 모래 애니메이션 | 417 | 2.00% | 1 |
| 중력 입력과 방향별 검사를 포함한 애니메이션 | 544 | 2.62% | 1 |
| 초기 배치까지 포함한 `hourglass_scene` | 874 | 4.20% | 1 |

서로 다른 상위 모듈과 인터페이스를 합성한 것이므로 단순히 타이머가 차이만큼의 LUT를 사용한다고 계산하면 안 됩니다. BRAM 전환은 저장 방식과 접근 구조 자체를 바꾼 것입니다.

## 아직 검증하지 않은 것

- 실제 IMU의 측정값·오차·노이즈, 움직이는 물체의 자세 판정.
- 실제 LCD의 전기·타이밍·전송 대역폭·표시 품질.
- 타이머 시간과 자유롭게 움직이는 모래의 정확한 동기화.
- 최종 보드 top의 핀 배치·I/O 전압·배치 및 배선·보드 다운로드.
- 네 면의 프레임·메모리·통신 처리량과 전력·배터리 지속 시간.
- PCB 연결과 FPC·배터리·보드의 실제 케이스 내장 가능성.

시뮬레이션 통과와 합성 자원 여유는 완성품 동작 보장이 아닙니다. 재현 명령과 한계를 함께 남겨 실제 하드웨어 검증과 구분합니다.

## 추가 개발 검증 — sand_budget

최초 공개의 17개 결과는 위 표와 JSON의 시점 기록으로 유지합니다. 새 `tb_sand_budget`은 별도로 다음을 확인했습니다.

- Icarus: 총 모래 12와 1,400 각각의 매초 목표량을 독립적인 정수 기준식과 비교.
- Vivado XSim: 12알 테스트 통과. 1·5·60·180·300초 설정, 큰 16비트 설정, pause/resume, 마지막 tick 후 enable 해제, 재시작·취소 우선순위와 0초를 포함.
- 현재는 목표 수 계산의 단위 검증이며, 실제 모래 통과량과 타이머를 연결한 통합 검증은 다음 단계.

관련 설명: [시간별 모래 목표량](timer-sand-budget.md).

## 30Hz 목표량 검증 — 2026-12-16

- Icarus: 1400알·30Hz, 12알·30Hz, 12알·1Hz를 각각 검사했습니다.
- Vivado XSim: 기본 1400알·30Hz 검사 통과. 매 갱신 목표량을 독립적인 정수 기준식과 비교했습니다.
- 5분 모드에서 갱신당 증가량 최대 1알, 허용 간격 6~7회, 마지막 9000번째 갱신에서 총 1400알을 확인했습니다.
- pause/resume·완료 직후 enable 해제·재시작·취소·설정값 저장·큰 16비트 설정과 0초 검사도 유지했습니다.
- 이번 변경은 목표량 계산의 단위 검증입니다. 기존 다른 하위 시스템의 동작은 바꾸지 않았으며 실제 통로 연결·표시 완료 시간 검증은 남아 있습니다.


## 중앙 통로 제한 검증 — 2026-12-16

- 새 tb_sand_grid_quota: Icarus와 Vivado XSim에서 각각 통과. 36×128 실제 벽 모양, 모래 8알, 130프레임 검사. 매 프레임 메모리 전체를 읽어 모래 수·벽·반대 공간의 모래 수와 순통과 카운터를 비교했습니다.
- 목표 0·1·2·3·8알, 한 프레임 안의 초과 방지, 수직·대각선, 양쪽 출발 방향, 역방향 반환 및 재통과, pause 중 내부 이동, 승인된 이동 도중 pause를 검사했습니다.
- 실제 sand_budget_clock 출력을 격자 한도 입력에 연결한 시험도 통과했습니다. 시험용 1초·8알·30회 갱신이며 실제 5분의 통과 속도·시각적 완료 시간을 증명하는 시험은 아닙니다.
- 변경한 sand_grid_bram의 기존 호출 회귀: tb_sand_grid_bram, tb_sand_animation, tb_sand_vessel, tb_sand_tilt, tb_hourglass_scene 모두 통과(5/5). tb_sand_vessel에는 기존 96알의 중앙 통로 왕복 검사가 포함됩니다.
- 생성된 Vivado 프로젝트에서 add_sand_grid_quota.tcl 등록 및 테스트 top 선택 통과.

새 구현과 재현 명령은 [중앙 통로 제한](sand-neck-quota.md)에 기록했습니다. 최초 공개 17개 결과 JSON은 당시 기록으로 유지합니다. scene·타이머·센서·LCD를 모두 묶은 보드 top 검증은 아닙니다.

### 단독 모듈 합성

Vivado 2026.1, xc7a35tcpg236-1, sand_grid_quota 기본 매개변수(36×128, TOTAL_GRAINS=1400, 벽·통로 제어 켬)로 OOC 합성 통과. Slice LUT 524/20,800(2.52%), 레지스터 78, RAMB18 1개, DSP 0개입니다. 오류·중대 경고·경고는 0개였습니다. 이 수치는 격자·벽·순통과 제어만 포함하고 시간 목표량·중력 변환·초기 배치·LCD·센서는 포함하지 않습니다. 배치·배선이나 타이밍 충족 검증도 아닙니다.


## 시간별 보정 전달 — 2026-12-18

새 tb_sand_budget_lookahead, tb_sand_transfer, tb_hourglass_timed_scene, tb_timed_capacity 4개를 Icarus와 Vivado XSim에서 각각 통과했습니다. 선행 목표는 1400알·60/180/300초의 모든 갱신을 독립 정수식으로 검사했고, 출구는 직립 100회 50/50을 확인했습니다. native 36×128 전체 세션은 8알로 검사하며 pause 중 내부 이동·이동 중 예약 취소·수평 보정·수량 보존을 확인했습니다. 실제 1400알·60초 프리셋은 초기 8구간이 기본 400000클럭 안에 끝나고 수량이 보존됨을 확인했습니다. 전체 300초 BRAM 세션을 실제 길이로 실행한 결과는 아닙니다.

기존 tb_sand_budget, tb_sand_budget_clock, tb_sand_grid_bram, tb_sand_animation, tb_sand_tilt, tb_hourglass_scene, tb_sand_vessel, tb_sand_grid_quota 8개도 통과했습니다. 벽 기준식은 승인된 2칸 smoothstep으로 갱신했고 기존 96알 왕복 검사도 유지했습니다.

Vivado 2026.1 / xc7a35tcpg236-1에서 hourglass_timed_scene native 기본값으로 OOC 합성 통과: LUT 1667/20800(8.01%), 레지스터 498, RAMB18 1개, DSP 9개. FIFO는 distributed RAM입니다. 오류·중대 경고 0개이며 상수 전파 중 불필요한 DSP 인스턴스 제거 경고 1개가 있었습니다. 초기 배치·목표 계산·전달·중력 격자 하위 시스템의 수치이며 LCD/IMU/보드 top과 배치·배선 타이밍 검증은 포함하지 않습니다. 새 scripts/check_timed_synthesis.tcl로 재현할 수 있습니다.

재현 명령과 정확도·메모리 중재 조건은 [시간별 보정 전달](timed-sand-transfer.md)에 기록했습니다. 최초 공개 17개 결과 JSON은 시점 기록으로 유지합니다.


## 센서·제품 제어·픽셀 통합 — 2026-12-18

새 테스트 9개(tb_hourglass_pose, tb_hourglass_app, tb_i2c_register_master, tb_qmi8658_control, tb_lcd_spi_init, tb_hourglass_display, tb_hourglass_raster, tb_hourglass_system, tb_hourglass_rgb_guard)를 Icarus와 Vivado XSim에서 통과했습니다. 두 전체 스트림 프레임과 전체 180×640 래스터 프레임, bank coherence·backpressure·180도 방향·DE 파이프라인·RGB666 배선 순서를 검사했습니다. I2C 모델은 쓰기·반복 START·ACK/NACK·clock stretch·정지된 버스 타임아웃을, QMI 프로파일 모델은 주소 탐색·리셋·AHB 명령·잠금 12바이트·endian·초기 샘플 폐기를 검사합니다. 가상 가속도·버튼에서 시작·눕힘 정지·재개·취소·재시작과 전체 화면 출력까지 통합 검사했습니다. 실제 센서·패널 측정은 아닙니다.

기존 tb_hourglass_timed_scene과 tb_timed_capacity도 Vivado에서 회귀 통과했습니다. native 격자의 수량 보존·수평 보정·FIFO 취소·1400알 초기 용량 검사를 유지합니다. 저장소에 총 33개 테스트벤치가 있으나 이번 변경에서 전체 33개를 모두 재실행했다고 주장하지 않습니다.

Vivado 2026.1 / xc7a35tcpg236-1에서 hourglass_sensor_top, RASTER_MODE=1, native 1400알·180×640을 I/O 버퍼와 함께 합성했습니다. LUT 4667/20800(22.44%), 레지스터 1074, RAMB18 2개, DSP 12개입니다. SCL/SDA의 물리 IOBUF 2개 존재를 검사했습니다. 오류·중대 경고 0개, 일반 경고 14개(고정 프리셋의 상위 0비트·래스터 모드에서 불필요한 stream 신호 제거·상수 DSP 제거)입니다.

처음 OOC 합성은 I/O buffer 삽입을 생략해 I2C tristate를 논리로 변환하는 중대 경고가 발생했습니다. 자원 검사 방식을 일반 합성으로 바꾸고 IOBUF 보존을 검증하여 해소했습니다. 경고를 숨겨 통과로 처리한 것이 아닙니다. 이 결과는 동작 중인 센서·제어·모래·렌더러 경계이며 아직 미설정된 물리 패널 초기화 프로파일과 핀·전압·실제 PCLK·배치 및 배선 검증을 포함하지 않습니다.

새 scripts/check_system_synthesis.tcl로 재현합니다. 요약은 [system-briefing.md](system-briefing.md), 패널 정보의 출처와 미확정 값은 [panel-hd338003c30.md](panel-hd338003c30.md)에 기록했습니다.

추가 tb_hourglass_rgb_guard도 Icarus·Vivado에서 통과했습니다. 기본 물리 top 전체를 연결해 버튼 없는 전원 초기 리셋, IMU 기준 대기, 패널 미설정 상태의 출력 비활성화를 검사했습니다. FIFO 좌우 레인 합과 전체 이동 중 수량 일치도 기존 timed scene 검사에 추가해 통과했습니다.


## 30핀 MCU 원본 검토·스트림 경로 — 2026-12-19

사용자 제공 20쪽 원본의 표·FPC 도면·SPI 및 8080 타이밍을 확인했다. 12월 18일 RGB666 래스터 검증은 당시 채팅 가정의 논리 시험으로만 유효하며 실제 이 PDF의 패널 구동을 검증한 것이 아니다. 관련 현재 설명은 panel-hd338003c30.md로 정정했다.

새 tb_lcd_mcu8080_write와 tb_lcd_mcu_frame이 Icarus와 Vivado 2026.1 XSim에서 모두 통과했다. 32개 명령/데이터의 setup·WR low·hold, 수락 이후 enable 해제에도 완료, 기본 비활성 guard, reset을 확인했다. 180×640 전체 화면 두 장(230400개 픽셀)을 가상 prefix와 함께 보내 순서·데이터·전송 대기·화면 끝 bus drain을 확인했고, 잘못된 first/last와 빈 prefix 차단도 검사했다. 가상 prefix는 패널 초기화나 실제 LCD 명령이 아니다. 기존 tb_hourglass_display와 tb_hourglass_system도 Icarus에서 회귀 통과했다. 이번에 저장소의 전체 35개를 재실행한 것은 아니다.

scripts/create_project.tcl은 Vivado batch에서 파일 등록·compile order와 기본 hourglass_sensor_top / tb_hourglass_system 선택을 통과했다. 이미 열려 있는 사용자 GUI 프로젝트를 자동으로 닫거나 바꾸지 않는다. GUI에서 새 설정을 적용하려면 add_hourglass_system.tcl을 source한다.

스트림 모드 hourglass_sensor_top, RASTER_MODE=0, native 1400알·180×640, xc7a35tcpg236-1을 일반 합성했다. LUT 4681/20800(22.50%), FF 1057, RAMB18 2개, DSP 12개이고 I2C IOBUF 2개 보존을 검사했다. 오류·중대 경고 0개, 일반 경고 52개다. 전부 사용하지 않는 raster 포트/레지스터 제거, 고정 설정값의 상위 0비트, 상수 DSP 제거에 해당하며 경고를 숨기지 않았다. 재현은 scripts/check_system_synthesis.tcl, 결과는 .local/system-stream-synthesis/utilization.rpt다. 이 수치는 센서·제품·모래·스트림 렌더러 코어이며 새 MCU bus/prefix를 한 top으로 묶어 측정한 사용량이 아니다.

scripts/check_mcu_synthesis.tcl로 새 두 모듈을 활성화한 시험 설정에서 각각 OOC 합성했다. lcd_mcu8080_write는 LUT 6/FF 24, lcd_mcu_frame은 LUT 50/FF 25다. packetizer의 prefix는 길이 2·상수 0 시험 값이며 실제 명령의 자원 사용량이나 초기화가 검증된 것이 아니다. 두 합성 모두 오류·중대 경고 0개, 일반 경고는 각 설계에서 상수 출력 관련 2개씩이며 도구 세션 마지막 요약은 누적 4개다. 실제 프로파일과 통합하면 사용량이 달라진다.

새 MCU16 전송부는 기존 RGB565 ready/valid 코어에 연결할 수 있는 별도 경계다. 아직 정확한 IC·납품 모드·I/O 전압·백라이트·리셋/초기화·RAM 명령·RGB565 지원·핀 제약이 없으므로 자동 초기화 제품 top, 배치·배선, 보드 다운로드, 실제 센서/패널 동작은 확인하지 않았다. 기존 사용자 sand_seed.v의 작업 수정은 동일 hash로 보존했다.
