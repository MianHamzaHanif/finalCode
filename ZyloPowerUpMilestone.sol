// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

abstract contract Context {
    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }

    function _msgData() internal view virtual returns (bytes calldata) {
        return msg.data;
    }
}

abstract contract ReentrancyGuard {
    // Booleans are more expensive than uint256 or any type that takes up a full
    // word because each write operation emits an extra SLOAD to first read the
    // slot's contents, replace the bits taken up by the boolean, and then write
    // back. This is the compiler's defense against contract upgrades and
    // pointer aliasing, and it cannot be disabled.

    // The values being non-zero value makes deployment a bit more expensive,
    // but in exchange the refund on every call to nonReentrant will be lower in
    // amount. Since refunds are capped to a percentage of the total
    // transaction's gas, it is best to keep them low in cases like this one, to
    // increase the likelihood of the full refund coming into effect.

    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;

    uint256 private _status;

    constructor() {
        _status = _NOT_ENTERED;
    }

    /**
     * @dev Prevents a contract from calling itself, directly or indirectly.
     * Calling a nonReentrant function from another nonReentrant
     * function is not supported. It is possible to prevent this from happening
     * by making the nonReentrant function external, and make it call a
     * private function that does the actual work.
     */

    modifier nonReentrant() {
        // On the first call to nonReentrant, _notEntered will be true

        require(_status != _ENTERED, "ReentrancyGuard: reentrant call");

        // Any calls to nonReentrant after this point will fail

        _status = _ENTERED;
        _;

        // By storing the original value once again, a refund is triggered (see
        // https://eips.ethereum.org/EIPS/eip-2200)

        _status = _NOT_ENTERED;
    }
}

abstract contract Ownable is Context {
    address private _owner;

    event OwnershipTransferred(
        address indexed previousOwner,
        address indexed newOwner
    );

    constructor() {
        _transferOwnership(_msgSender());
    }

    modifier onlyOwner() {
        _checkOwner();
        _;
    }

    function owner() public view virtual returns (address) {
        return _owner;
    }

    function _checkOwner() internal view virtual {
        require(owner() == _msgSender(), "Ownable: caller is not the owner");
    }

    function renounceOwnership() public virtual onlyOwner {
        _transferOwnership(address(0));
    }

    function transferOwnership(address newOwner) public virtual onlyOwner {
        require(
            newOwner != address(0),
            "Ownable: new owner is the zero address"
        );
        _transferOwnership(newOwner);
    }

    function _transferOwnership(address newOwner) internal virtual {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}

interface IZyloPowerUp {
    function getPowerUpLength(address _user, uint256 unit) external view returns (uint256);
    function getMilestoneCount(address _user, uint256 unit) external view returns (uint256);
    function totalTeamClaimInUnit(address user, uint256 unit) external view returns (uint256);
    function totalSelfClaimInUnit(address user, uint256 unit) external view returns (uint256);
    function inceptStartTime() external view returns(uint256);
}

interface IZyloPowerUpDrop {
    function totalSelfClaimInUnit(address user, uint256 unit) external view returns (uint256);
}

contract ZyloPowerUpMilestone is Ownable, ReentrancyGuard {

    IERC20 public token;
    using SafeERC20 for IERC20;

    address public immutable BURN_ADDRESS;
    IZyloPowerUp public immutable ZyloPowerUp;
    IZyloPowerUpDrop public immutable ZyloPowerUpDrop;

    uint256 public totalPartnerAmount;
    uint256 public milestoneStartTime;
    uint256 public MAX_MONTHS_PER_CALL = 3;
    uint256 public LOCK_DURATION = 60 days;
    uint256 public secondsInOneMonth = 30 days;

    uint256[6] public unitFeePercent = [1,2,3,4,5,6];

    mapping(uint256 => address[]) public milestoneUsers;
    mapping (address => uint256) public claimXTotalSelfPowerUp;
    mapping(uint256 => uint256) public milestoneAchieversCount;
    mapping(address => uint256) public totalPartnerAmountAddress;
    mapping(address => mapping(uint256 => bool)) public milestoneClaimed;
    mapping(address => mapping(uint256 => uint256)) public nextUnlockIndex;
    mapping(address => mapping(address => bool)) public isPartnerUsedPerUser;
    mapping(address => mapping(uint256 => uint256)) public lastProcessedMonth;
    mapping(address => mapping(uint256 => uint256)) public milestoneHistoryIndex;
    mapping (address => mapping(uint256 => uint256)) public claimXSelfUnitPowerUp;
    mapping(address => mapping(uint256 => bool)) public powerUpMilestoneUnLockBool;
    mapping (address => mapping(uint256 => uint256)) public claimXReferralUnitPowerUp;
    mapping(address => mapping(uint256 => uint256)) public powerUpMilestoneUnLockOnTime;
    mapping (address => mapping(uint256 => uint256)) public claimXSelfUnitPowerUpAirDrop;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public monthlyClaimX;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public monthlyClaimTotalX;
    mapping(address => mapping(uint256 => mapping(uint256 => bool))) public powerUpMilestoneUnLock;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public powerUpMilestoneUnLockTime;

    struct Req {
        uint256 sparkup;   // Milestone 0
        uint256 flicker;   // Milestone 1
        uint256 ai;        // Milestone 2
        uint256 apex;      // Milestone 3
        uint256 universe;  // Milestone 4
    }
    mapping(uint256 => Req) public selfReq;
    mapping(uint256 => Req) public teamMilestoneReq;

    struct PartnerAccount {
        address account;
        uint256 percentage;
    }
    mapping(address  => PartnerAccount[]) public partnerAccounts;

    struct claimXHistory {
        uint256 amount;
        uint256 time;
    }
    mapping(address =>  mapping(uint256 => claimXHistory[])) public userClaimXHistory;

    struct PartnerLock {
        uint256 amount;
        uint256 claimed;
        uint256 startTime;
        uint256 duration;
    }
    mapping(address => mapping(uint256 => PartnerLock[])) public partnerLockedMilestone;

    struct LockedHistory {
        uint256 amount;
        uint256 time;
    }
    mapping(address =>  mapping(uint256 => LockedHistory[])) public userLockedHistory;

    struct PartnerClaimHistory {
        address user;
        uint256 amount;
        uint256 percentage;
        uint256 time;
        uint256 unit;
        address fromUser;
    }

    mapping (address => PartnerClaimHistory[]) public partnerClaimHistory;

    struct MilestoneAchiever {
        address user;
        uint256 milestoneIndex;
        uint256 achievedTime;
        uint256 MilestoneAmount;
    }
    MilestoneAchiever[] public milestoneHistory;

    struct TopMilestoneRecord {
        address token;
        uint256 amount;
        uint256 periodIndex;
        uint8 milestoneType;
        uint256 time;
    }
    mapping(address => TopMilestoneRecord[]) public userTopMilestoneHistory;

    struct PeriodDeposit {
        address topUser;
        uint256 topAmount;
        mapping(address => uint256) userDeposits;
        bool milestoneDistributed;
    }
    mapping(uint256 => PeriodDeposit) public dailyPowerUpUser;
    mapping(uint256 => PeriodDeposit) public weeklyPowerUpUser;
    mapping(uint256 => PeriodDeposit) public monthlyPowerUpUser;
    mapping(uint256 => PeriodDeposit) public dailyPowerUpIncept;
    mapping(uint256 => PeriodDeposit) public weeklyPowerUpIncept;
    mapping(uint256 => PeriodDeposit) public monthlyPowerUpIncept;


    event ClaimX(address indexed _user, uint256 amount, uint256 unit);
    event MaxMonthsPerCallUpdated(uint256 oldValue, uint256 newValue);
    event MilestoneLocked(address indexed user, uint256 unit, uint256 amount);
    event LockedMilestoneClaim(address indexed user, uint256 amount, uint256 unit);
    event MilestoneReward(address indexed user, uint256 milestoneIndex, uint256 amount);
    event MilestoneUnlocked(address indexed user, uint256 milestoneIndex, uint256 month);
    event PartnerAdded(address indexed user, address indexed partner, uint256 percentage);
    event EmergencyWithdraw(address indexed token, uint256 amount, address indexed executor);
    event UserDepositUpdated(address indexed user, uint256 amount, uint256 period, string periodType);
    event UserInceptDepositUpdated(address indexed user, uint256 amount, uint256 period, string periodType);
    event MilestoneTokenUpdated(address indexed previousToken, address indexed newToken, address indexed updatedBy);
    event PartnerReward(address indexed user, address indexed partner, uint256 amount, uint256 percentage, uint256 unit);

    event TopMilestoneWinner(
        address indexed winner,
        uint8 milestoneType,
        uint256 periodIndex,
        address token,
        uint256 amount
    );

    event SelfReqUpdated(
        uint256 indexed milestoneIndex,
        uint256 sparkup,
        uint256 flicker,
        uint256 ai,
        uint256 apex,
        uint256 universe,
        address indexed updatedBy
    );

    event TeamMilestoneReqUpdated(
        uint256 indexed milestoneIndex,
        uint256 sparkup,
        uint256 flicker,
        uint256 ai,
        uint256 apex,
        uint256 universe,
        address indexed updatedBy
    );

    constructor(address _token, address _ZyloPowerUp, address _ZyloPowerUpDrop, address _burnAddress ) {

        require(_ZyloPowerUp != address(0), "Invalid ZyloPowerUp");
        require(_ZyloPowerUpDrop != address(0), "Invalid ZyloPowerUpDrop");
        require(_burnAddress != address(0), "Invalid burn address");

        token = IERC20(_token);
        ZyloPowerUp = IZyloPowerUp(_ZyloPowerUp);
        milestoneStartTime = ZyloPowerUp.inceptStartTime();
        ZyloPowerUpDrop = IZyloPowerUpDrop(_ZyloPowerUpDrop);
        BURN_ADDRESS = _burnAddress;

        // 1 — Starter Node
        selfReq[1]  = Req(0,1,0,1,0);      // 1 Flicker + 1 Apex
        teamMilestoneReq[1]  = Req(0,20,0,0,0);   // 20 Flicker in zone 3

        // 2 — Crypto Rider
        selfReq[2]  = Req(0,0,2,2,0);      // 2 AI + 2 Apex
        teamMilestoneReq[2]  = Req(0,25,5,0,0);   // 25 Flicker + 5 AI

        // 3 — Energy Miner
        selfReq[3]  = Req(0,0,3,3,0);      // 3 AI + 3 Apex
        teamMilestoneReq[3]  = Req(0,0,25,5,0);   // 25 AI + 5 Apex

        // 4 — AI Seeker
        selfReq[4]  = Req(0,0,5,5,0);      // 5 AI + 5 Apex
        teamMilestoneReq[4]  = Req(0,0,35,10,0);  // 35 AI + 10 Apex

        // 5 — Vortex Pilot
        selfReq[5]  = Req(0,0,7,7,0);      // 7 AI + 7 Apex
        teamMilestoneReq[5]  = Req(0,0,45,20,0);  // 45 AI + 20 Apex

        // 6 — Chain Commander
        selfReq[6]  = Req(0,0,10,10,0);    // 10 AI + 10 Apex
        teamMilestoneReq[6]  = Req(0,0,60,35,0);  // 60 AI + 35 Apex

        // 7 — Neural Master
        selfReq[7]  = Req(0,0,15,15,0);    // 15 AI + 15 Apex
        teamMilestoneReq[7]  = Req(0,0,75,50,0);  // 75 AI + 50 Apex

        // 8 — Crypto Elite
        selfReq[8]  = Req(0,0,0,30,5);     // 30 Apex + 5 Universe
        teamMilestoneReq[8]  = Req(0,0,100,100,0); // 100 AI + 100 Apex

        // 9 — Meta Champion
        selfReq[9]  = Req(0,0,0,40,12);    // 40 Apex + 12 Universe
        teamMilestoneReq[9]  = Req(0,0,150,130,0); // 150 AI + 130 Apex

        // 10 — Zylo Legend
        selfReq[10] = Req(0,0,0,80,25);    // 80 Apex + 25 Universe
        teamMilestoneReq[10] = Req(0,0,300,250,0); // 300 AI + 250 Apex
    }

    modifier onlyCaller() {
        require(msg.sender == address(ZyloPowerUp) , "Not authorized");
        _;
    }

    function getCurrentMonth() public view returns(uint256 month){
        uint256 elapsed = block.timestamp - milestoneStartTime;
        month = elapsed / secondsInOneMonth;
    }

    function updateMilestoneReq(address _user) external onlyCaller {

        uint256 month = getCurrentMonth();

        // Cache PowerUp lengths (self)
        uint256[5] memory powerUpLengths;
        for (uint256 i = 0; i < 5; i++) {
            try ZyloPowerUp.getPowerUpLength(_user, i) returns (uint256 len) {
                powerUpLengths[i] = len;
            } catch {
                powerUpLengths[i] = 0; // safe default if call fails
            }
        }

        // Cache Milestone counts (team)
        uint256[5] memory milestoneCounts;
        for (uint256 i = 0; i < 5; i++) {
            try ZyloPowerUp.getMilestoneCount(_user, i) returns (uint256 count) {
                milestoneCounts[i] = count;
            } catch {
                milestoneCounts[i] = 0; // safe default if call fails
            }
        }

        for (uint256 index = 1; index <= 10; index++) {

            if (index != 8 && powerUpMilestoneUnLockBool[_user][index]) continue;
            if (powerUpMilestoneUnLock[_user][month][index]) continue;

            // ---------------- SELF REQUIREMENT ----------------
            Req memory s = selfReq[index];
            if (powerUpLengths[0] < s.sparkup)  continue;
            if (powerUpLengths[1] < s.flicker)  continue;
            if (powerUpLengths[2] < s.ai)       continue;
            if (powerUpLengths[3] < s.apex)     continue;
            if (powerUpLengths[4] < s.universe) continue;

            // ---------------- TEAM REQUIREMENT ----------------
            Req memory r = teamMilestoneReq[index];

            uint256 sparkReq = r.sparkup;
            uint256 flickerReq = r.flicker;
            uint256 aiReq = r.ai;
            uint256 apexReq = r.apex;
            uint256 universeReq = r.universe;

            if (index == 8 && powerUpMilestoneUnLockBool[_user][8]) {
                sparkReq = (sparkReq * 80) / 100;
                flickerReq = (flickerReq * 80) / 100;
                aiReq = (aiReq * 80) / 100;
                apexReq = (apexReq * 80) / 100;
                universeReq = (universeReq * 80) / 100;
            }

            if (milestoneCounts[0] < sparkReq)  continue;
            if (milestoneCounts[1] < flickerReq) continue;
            if (milestoneCounts[2] < aiReq)      continue;
            if (milestoneCounts[3] < apexReq)    continue;
            if (milestoneCounts[4] < universeReq) continue;

            // ---------------- UNLOCK ----------------
            powerUpMilestoneUnLockBool[_user][index] = true;
            powerUpMilestoneUnLockOnTime[_user][index] = block.timestamp;

            powerUpMilestoneUnLock[_user][month][index] = true;
            powerUpMilestoneUnLockTime[_user][month][index] = block.timestamp;

            // ---------------- HISTORY ----------------
            uint256 historyIndex = milestoneHistory.length;

            milestoneHistory.push(
                MilestoneAchiever({
                    user: _user,
                    milestoneIndex: index,
                    achievedTime: block.timestamp,
                    MilestoneAmount: 0
                })
            );

            milestoneHistoryIndex[_user][index] = historyIndex;

            milestoneUsers[index].push(_user);
            milestoneAchieversCount[index]++;

            emit MilestoneUnlocked(_user, index, month);
        }
    }

    function getMilestoneAchieversLength(uint256 index) external view returns (uint256) {
        return milestoneUsers[index].length;
    }

    function getMilestoneHistoryLength() external view returns (uint256) {
        return milestoneHistory.length;
    }

    function addPartnerAccount(address[] calldata _accounts, uint256[] calldata _percentages) external nonReentrant {
        address _user = msg.sender;

        require(partnerAccounts[_user].length == 0, "Partners already added");
        require(_accounts.length == _percentages.length, "Length mismatch");
        require(_accounts.length > 0, "Empty input");
        require(_accounts.length <= 7, "Maximum 7 partners allowed");

        uint256 totalPercentage = 0;

        for (uint256 i = 0; i < _accounts.length; i++) {
            require(_accounts[i] != address(0), "Zero address");
            require(_percentages[i] > 0, "Invalid percentage");
            require(!isPartnerUsedPerUser[_user][_accounts[i]], "Partner repeated for this user");

            totalPercentage += _percentages[i];
            require(totalPercentage <= 100, "Total percentage exceeds 100");

            partnerAccounts[_user].push(
                PartnerAccount({
                    account: _accounts[i],
                    percentage: _percentages[i]
                })
            );

            isPartnerUsedPerUser[_user][_accounts[i]] = true;

            emit PartnerAdded(_user, _accounts[i], _percentages[i]);
        }
    }

    function getPartnerCount(address _user) public view returns (uint256) {
        return partnerAccounts[_user].length;
    }

    function getCurrentSelfClaimX(address _user, uint256 _unit) public view returns (uint256 _cSelfPU) {
        _cSelfPU = ZyloPowerUp.totalSelfClaimInUnit(_user, _unit);
        if (_cSelfPU <= claimXSelfUnitPowerUp[_user][_unit]) return 0;
        return _cSelfPU - claimXSelfUnitPowerUp[_user][_unit];
    }

    function getCurrentReferralClaimX(address _user, uint256 _unit) public view returns (uint256 _cTeamPU) {
        _cTeamPU = ZyloPowerUp.totalTeamClaimInUnit(_user, _unit);
        if (_cTeamPU <= claimXReferralUnitPowerUp[_user][_unit]) return 0;
        return _cTeamPU - claimXReferralUnitPowerUp[_user][_unit];
    }

    function getCurrentSelfClaimXAirDrop(address _user, uint256 _unit) public view returns (uint256 _cSelfPU) {
        _cSelfPU = ZyloPowerUpDrop.totalSelfClaimInUnit(_user, _unit);
        if (_cSelfPU <= claimXSelfUnitPowerUpAirDrop[_user][_unit]) return 0;
        return _cSelfPU - claimXSelfUnitPowerUpAirDrop[_user][_unit];
    }

    function claimX(uint256 _unit) external nonReentrant {
        address _user = msg.sender;

        _autoProcessPreviousMonth(_user, _unit);

        uint256 _cSelfPU = getCurrentSelfClaimX(_user, _unit);
        uint256 _cTeamPU = getCurrentReferralClaimX(_user, _unit);
        uint256 _cAirDrop = getCurrentSelfClaimXAirDrop(_user, _unit);
        uint256 _totalPU = _cSelfPU + _cTeamPU + _cAirDrop;
        require(_totalPU > 0, "Unit cap Reached");

        userClaimXHistory[_user][_unit].push(claimXHistory({
            amount: _totalPU,
            time: block.timestamp
        }));

        claimXSelfUnitPowerUp[_user][_unit] += _cSelfPU;
        claimXReferralUnitPowerUp[_user][_unit] += _cTeamPU;
        claimXSelfUnitPowerUpAirDrop[_user][_unit] += _cAirDrop;

        uint256 currentMonth = (block.timestamp - milestoneStartTime) / secondsInOneMonth;
        monthlyClaimX[_user][_unit][currentMonth] += _totalPU;
        monthlyClaimTotalX[_user][_unit][currentMonth] += _totalPU;
        claimXTotalSelfPowerUp[_user] += _totalPU;

        _distributeToPartners(_user, _totalPU, _unit);
        emit ClaimX(_user, _totalPU, _unit);
    }

    function _distributeToPartners( address _user, uint256 _amount, uint256 _unit) internal {

        uint256 fee = 0;
        if (_unit < unitFeePercent.length && unitFeePercent[_unit] > 0) {
            fee = (_amount * unitFeePercent[_unit]) / 100;
            token.safeTransfer(owner(), fee);
        }

        uint256 remainingAfterFee = _amount - fee;

        PartnerAccount[] memory partners = partnerAccounts[_user];
        uint256 distributed;

        for (uint256 i = 0; i < partners.length; i++) {
            uint256 share = (remainingAfterFee * partners[i].percentage) / 100;
            if (share > 0) {
                token.safeTransfer(partners[i].account, share);
                partnerClaimHistory[_user].push(
                    PartnerClaimHistory({
                        user: partners[i].account,
                        amount: share,
                        percentage: partners[i].percentage,
                        time: block.timestamp,
                        unit: _unit,
                        fromUser: _user
                    })
                );
                totalPartnerAmount += share;
                totalPartnerAmountAddress[partners[i].account] += share;
                distributed += share;
            }
            emit PartnerReward(_user, partners[i].account, share, partners[i].percentage, _unit);
        }

        uint256 remaining = remainingAfterFee - distributed;
        if (remaining > 0) {
            token.safeTransfer(_user, remaining);
        }
    }

    function _autoProcessPreviousMonth(address _user, uint256 _unit) internal {

        uint256 currentMonth = (block.timestamp - milestoneStartTime) / secondsInOneMonth;
        if (currentMonth == 0) return;

        uint256 lastMonth = lastProcessedMonth[_user][_unit];
        uint256 endMonth = currentMonth - 1;

        if (lastMonth > endMonth) return;

        uint256 processed;

        for (uint256 m = lastMonth; m <= endMonth && processed < MAX_MONTHS_PER_CALL; m++) {

            if (powerUpMilestoneUnLock[_user][m][8]) {

                uint256 totalMonthClaim = monthlyClaimX[_user][_unit][m];

                if (totalMonthClaim > 0) {

                    monthlyClaimX[_user][_unit][m] = 0;

                    uint256 half = totalMonthClaim / 2;

                    uint256 burnAmount = (half * 35) / 100;
                    token.safeTransfer(BURN_ADDRESS, burnAmount);

                    uint256 lockAmount = (half * 65) / 100;
                    _lockForPartners(_user, _unit, lockAmount);
                }
            }

            // ✅ ALWAYS advance (processed OR skipped)
            lastProcessedMonth[_user][_unit] = m + 1;

            processed++;
        }
    }

    function _lockForPartners(address _user, uint256 _unit, uint256 lockAmount) internal {
        partnerLockedMilestone[_user][_unit].push(
            PartnerLock({
                amount: lockAmount,
                claimed: 0,
                startTime: block.timestamp,
                duration: LOCK_DURATION
            })
        );
        emit MilestoneLocked(_user, _unit, lockAmount);
    }

    function getUserClaimXDetailsLength(address _user, uint256 _unit) public view returns (uint256) {
        return userClaimXHistory[_user][_unit].length;
    }

    ////////////////////////  Elite ////////////////////////////////////////////////////

    function EliteAmountPagination(address _user, uint256 _unit, uint256 from, uint256 to) public view returns (uint256 totalVested) {
        PartnerLock[] storage locks = partnerLockedMilestone[_user][_unit];

        if (to > locks.length) {
            to = locks.length;
        }

        for (uint256 i = from; i < to; i++) {

            if (block.timestamp <= locks[i].startTime) continue;

            uint256 elapsed = block.timestamp - locks[i].startTime;

            uint256 vested;
            if (elapsed >= locks[i].duration) {
                vested = locks[i].amount;
            } else {
                vested = (locks[i].amount * elapsed) / locks[i].duration;
            }

            if (vested > locks[i].claimed) {
                totalVested += (vested - locks[i].claimed);
            }
        }
    }

    function claimLockedMilestonePagination(uint256 _unit, uint256 from, uint256 to) external nonReentrant {

        address _user = msg.sender;
        PartnerLock[] storage locks = partnerLockedMilestone[_user][_unit];

        require(from < to, "Invalid range");
        require(to <= locks.length, "Out of bounds");

        uint256 claimable;

        for (uint256 i = from; i < to; i++) {

            if (block.timestamp <= locks[i].startTime) continue;

            uint256 elapsed = block.timestamp - locks[i].startTime;
            uint256 vested;

            if (elapsed >= locks[i].duration) {
                vested = locks[i].amount;
            } else {
                vested = (locks[i].amount * elapsed) / locks[i].duration;
            }

            if (vested > locks[i].claimed) {
                uint256 delta = vested - locks[i].claimed;
                locks[i].claimed += delta;
                claimable += delta;
            }
        }

        require(claimable > 0, "Nothing to claim");

        userLockedHistory[_user][_unit].push(
            LockedHistory({
                amount: claimable,
                time: block.timestamp
            })
        );

        _distributeToPartners(_user, claimable, _unit);

        emit LockedMilestoneClaim(_user, claimable, _unit);
    }

    function getUserLockedDetailsLength(address _user, uint256 _unit) public view returns (uint256) {
        return userLockedHistory[_user][_unit].length;
    }

    function getPartnerClaimHistoryLength(address _user) public view returns(uint256) {
        return partnerClaimHistory[_user].length;
    }

    function getPartnerLockLength(address user, uint256 level) public view returns(uint256) {
        return partnerLockedMilestone[user][level].length;
    }

    /////////////////////////////////////////////////////////////////////////////////////////////////////////////////

    function updateTopPowerUP(address _user, uint256 _amount, uint256 _month, uint256 _week, uint256 _day) external onlyCaller {

        monthlyPowerUpUser[_month].userDeposits[_user] += _amount;
        if (monthlyPowerUpUser[_month].userDeposits[_user] > monthlyPowerUpUser[_month].topAmount) {
            monthlyPowerUpUser[_month].topAmount = monthlyPowerUpUser[_month].userDeposits[_user];
            monthlyPowerUpUser[_month].topUser = _user;
            emit UserDepositUpdated(_user, monthlyPowerUpUser[_month].userDeposits[_user], _month, "monthly");
        }

        weeklyPowerUpUser[_week].userDeposits[_user] += _amount;
        if (weeklyPowerUpUser[_week].userDeposits[_user] > weeklyPowerUpUser[_week].topAmount) {
            weeklyPowerUpUser[_week].topAmount = weeklyPowerUpUser[_week].userDeposits[_user];
            weeklyPowerUpUser[_week].topUser = _user;
            emit UserDepositUpdated(_user, weeklyPowerUpUser[_week].userDeposits[_user], _week, "weekly");
        }

        dailyPowerUpUser[_day].userDeposits[_user] += _amount;
        if (dailyPowerUpUser[_day].userDeposits[_user] > dailyPowerUpUser[_day].topAmount) {
            dailyPowerUpUser[_day].topAmount = dailyPowerUpUser[_day].userDeposits[_user];
            dailyPowerUpUser[_day].topUser = _user;
             emit UserDepositUpdated(_user, dailyPowerUpUser[_day].userDeposits[_user], _day, "daily");
        }
    }

    function updateTopPowerUpIncept(address _user, uint256 _amount, uint256 _month, uint256 _week, uint256 _day) external onlyCaller {
        monthlyPowerUpIncept[_month].userDeposits[_user] += _amount;
        if (monthlyPowerUpIncept[_month].userDeposits[_user] > monthlyPowerUpIncept[_month].topAmount) {
            monthlyPowerUpIncept[_month].topAmount = monthlyPowerUpIncept[_month].userDeposits[_user];
            monthlyPowerUpIncept[_month].topUser = _user;
            emit UserInceptDepositUpdated(_user, monthlyPowerUpIncept[_month].userDeposits[_user], _month, "monthly");
        }

        weeklyPowerUpIncept[_week].userDeposits[_user] += _amount;
        if (weeklyPowerUpIncept[_week].userDeposits[_user] > weeklyPowerUpIncept[_week].topAmount) {
            weeklyPowerUpIncept[_week].topAmount = weeklyPowerUpIncept[_week].userDeposits[_user];
            weeklyPowerUpIncept[_week].topUser = _user;
            emit UserInceptDepositUpdated(_user, weeklyPowerUpIncept[_week].userDeposits[_user], _week, "weekly");
        }

        dailyPowerUpIncept[_day].userDeposits[_user] += _amount;
        if (dailyPowerUpIncept[_day].userDeposits[_user] > dailyPowerUpIncept[_day].topAmount) {
            dailyPowerUpIncept[_day].topAmount = dailyPowerUpIncept[_day].userDeposits[_user];
            dailyPowerUpIncept[_day].topUser = _user;
            emit UserInceptDepositUpdated(_user, dailyPowerUpIncept[_day].userDeposits[_user], _day, "daily");
        }
    }

    function getUserDepositMonthly(uint256 period, address user) external view returns (uint256) {
        return monthlyPowerUpUser[period].userDeposits[user];
    }

    function getUserDepositWeekly(uint256 period, address user) external view returns (uint256) {
        return weeklyPowerUpUser[period].userDeposits[user];
    }

    function getUserDepositDaily(uint256 period, address user) external view returns (uint256) {
        return dailyPowerUpUser[period].userDeposits[user];
    }

    function isMonthlyMilestoneDistributed(uint256 period) external view returns (bool) {
        return monthlyPowerUpUser[period].milestoneDistributed;
    }

    function isWeeklyMilestoneDistributed(uint256 period) external view returns (bool) {
        return weeklyPowerUpUser[period].milestoneDistributed;
    }

    function isDailyMilestoneDistributed(uint256 period) external view returns (bool) {
        return dailyPowerUpUser[period].milestoneDistributed;
    }

    function getMonthlyTopUser(uint256 period) external view returns (address topUser, uint256 topAmount) {
        PeriodDeposit storage p = monthlyPowerUpUser[period];
        return (p.topUser, p.topAmount);
    }

    function getWeeklyTopUser(uint256 period) external view returns (address topUser, uint256 topAmount) {
        PeriodDeposit storage p = weeklyPowerUpUser[period];
        return (p.topUser, p.topAmount);
    }

    function getDailyTopUser(uint256 period) external view returns (address topUser, uint256 topAmount) {
        PeriodDeposit storage p = dailyPowerUpUser[period];
        return (p.topUser, p.topAmount);
    }

    function getUserInceptMonthly(uint256 period, address user) external view returns (uint256) {
        return monthlyPowerUpIncept[period].userDeposits[user];
    }

    function getUserInceptWeekly(uint256 period, address user) external view returns (uint256) {
        return weeklyPowerUpIncept[period].userDeposits[user];
    }

    function getUserInceptDaily(uint256 period, address user) external view returns (uint256) {
        return dailyPowerUpIncept[period].userDeposits[user];
    }

    function isMonthlyInceptMilestoneDistributed(uint256 period) external view returns (bool) {
        return monthlyPowerUpIncept[period].milestoneDistributed;
    }

    function isWeeklyInceptMilestoneDistributed(uint256 period) external view returns (bool) {
        return weeklyPowerUpIncept[period].milestoneDistributed;
    }

    function isDailyInceptMilestoneDistributed(uint256 period) external view returns (bool) {
        return dailyPowerUpIncept[period].milestoneDistributed;
    }

    function getMonthlyInceptTopUser(uint256 period) external view returns (address topUser, uint256 topAmount) {
        PeriodDeposit storage p = monthlyPowerUpIncept[period];
        return (p.topUser, p.topAmount);
    }

    function getWeeklyInceptTopUser(uint256 period) external view returns (address topUser, uint256 topAmount) {
        PeriodDeposit storage p = weeklyPowerUpIncept[period];
        return (p.topUser, p.topAmount);
    }

    function getDailyInceptTopUser(uint256 period) external view returns (address topUser, uint256 topAmount) {
        PeriodDeposit storage p = dailyPowerUpIncept[period];
        return (p.topUser, p.topAmount);
    }

    function getuserTopMilestoneHistoryLength(address _user) external view returns (uint256) {
        return userTopMilestoneHistory[_user].length;
    }

    function emergencyWithdrawToken(address _token, uint256 _amount) external onlyOwner {
         require(_token != address(token), "Cannot withdraw main reward token");
         uint256 contractBalance = IERC20(_token).balanceOf(address(this));
         require(contractBalance >= _amount, "Insufficient token balance");
        IERC20(_token).safeTransfer(owner(), _amount);
        emit EmergencyWithdraw(_token, _amount, msg.sender);
    }
}