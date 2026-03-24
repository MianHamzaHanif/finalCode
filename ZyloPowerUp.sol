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

interface IZyloPowerUpMilestone {
    function updateMilestoneReq(address _user) external;
    function updateTopPowerUP(address _user, uint256 _amount, uint256 _month, uint256 _week, uint256 _day) external;
    function updateTopPowerUpIncept(address _user, uint256 _amount, uint256 _month, uint256 _week, uint256 _day) external;
}

contract ZyloPowerUp is Ownable, ReentrancyGuard {

    IERC20 public token;
    using SafeERC20 for IERC20;
    IZyloPowerUpMilestone public ZyloPowerUpMilestone;

    bool public airDropStart = false;
    address public inceptRootAddress;

    uint256 public immutable inceptStartTime;
    uint256 public totalPowerUpUsers;
    uint256 public totalPowerUpToken;
    uint256 public totalInspectNowUsers;
    uint256 public totalActivePowerUpToken;
    
    uint256 public blockSecond = 1;
    uint256 public currentMonth = 0;
    uint256 public chainLength = 10;
    uint256 public baseDivider = 100;
    uint256 public dayReqOnStart = 7;
    uint256 public nextUserId = 123456;
    uint256 public MAX_WHITELIST = 5000;
    uint256 public levelBaseDivider = 100;
    uint256 public minimumUnitToken = 1e18;
    uint256 public secondsInOneDay = 1 days;
    uint256 public secondsInOneWeek = 1 weeks;
    uint256 public secondsInOneMonth = 30 days;

    uint256[] public powerUpPattern;
    uint256[6] public powerUpUnitX = [150, 200, 250, 300, 300, 300];
    uint256[10] public powerUpLevelPercentages = [10, 8, 6, 5, 5, 4, 3, 3, 3, 2];
    uint256[6] public getUnitMax = [10000e18, 50000e18, 100000e18, 250000e18, 500000e18, type(uint256).max];

    mapping(uint => bool) private idExists;
    mapping(address => bool) public userDirectionUp;
    mapping(address => uint256) public userAssetIndex;
    mapping(uint256 => uint256) public whitelistCount;
    mapping(uint256 => address[]) public whitelistArray;                   
    mapping(uint256 => uint256) public airDropPercentage;
    mapping(uint256 =>address) public getZyloIDtoaddress;
    mapping(address => uint256) public getAddressToZyloID;
    mapping(uint256 => uint256) public dailyPowerUpAmount;
    mapping(uint256 => string) public dailyPowerUpPercentage;
    mapping(uint256 => uint256) public airDropLevelPercentage;
    mapping(uint256 => mapping(address => bool)) public isWhitelisted;     
    mapping(address => mapping(uint256 => uint256)) public inceptCount;
    mapping(address => mapping(uint256 => uint256)) public currentUnitCN;
    mapping(address => mapping(uint256 => uint256)) public airDropAmount;
    mapping(uint256 => mapping(address => uint256)) public whitelistIndex;
    mapping(address => mapping(uint256 => bool)) public powerUpLevelUnLock;
    mapping(address => mapping(uint256 => uint256)) public totalUnitPowerUp;
    mapping(address => mapping(uint256 => uint256)) public checkClaimedAmount;
    mapping(address => mapping(uint256 => uint256)) public userMilestoneCount;
    mapping(address => mapping(uint256 => uint256)) public userUnitCountofTeam;
    mapping(address => mapping(uint256 => uint256)) public userUnitCountofSelf;
    mapping (address => mapping(uint256 => uint256)) public cuurentActiveIndex;
    mapping(address => mapping(uint256 => uint256)) public totalSelfClaimInUnit;
    mapping(address => mapping(uint256 => uint256)) public totalTeamClaimInUnit;
    mapping(address => mapping (uint256 => uint256)) public totalPowerUpSelfUnit;
    mapping(address => mapping(uint256 => uint256)) public powerUpLevelUnLockTime;
    mapping(address => mapping(uint256 => uint256)) public totalTeamVestingClaimInUnit;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public checkIndex;
    mapping(address => mapping(uint256 => mapping(uint256 => address)))public inceptNodeAddress;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public checkClaimedUnitAmount;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public userUnitCountofTeamWhite;

    struct TeamReq {
        uint256 Spark;
        uint256 Flicker;
        uint256 AI;
        uint256 Apex;
        uint256 Universe;
        uint256 totalActiveUnits;
    }
    TeamReq[] public teamRequirements;

    struct ReqSelf {
        uint256 sparkup;  
        uint256 flicker;   
        uint256 ai;        
        uint256 apex;      
        uint256 universe; 
    }
    mapping(uint256 => ReqSelf) public selfReq;

    struct UserInfo {
        string name;
        address inceptAddress; 
        uint256 registeredTime;
        uint256 powerUPTotalToken;
        uint256 countDirectIncept;
        uint256 TotalTeamUnderIncept;
    }
    mapping(address => UserInfo) public userDetails;

    struct powerUpDetails {
        uint256 powerUpToken; 
        uint256 powerUpActiveToken;
        uint256 powerUpTime; 
        uint256 powerUpMonth;
        uint256 powerUpBlock;
        uint256 powerUpRemainingBlock;
        uint256 assetsNo;
        uint256 unitAssetX;
        uint256 totalpowerUp;
        uint256 selfClaimed;
        bool unPowerUp;
    }
    mapping(address => mapping(uint256 => powerUpDetails[])) public userPowerUpDetails;

    struct claimHistory {
        uint256 amount;
        uint256 time;
        uint256 assetsNo;
    }
    mapping(address =>  mapping(uint256 => claimHistory[])) public userClaimHistory;
    mapping(address =>  mapping(uint256 => claimHistory[])) public userVestingClaimHistory;
    mapping(address =>  mapping(uint256 => claimHistory[])) public userVestingWhiteListedHistory;

    struct powerUpHistory {
        uint256 amount;
        uint256 time;
    }
    mapping(address =>  mapping(uint256 => powerUpHistory[])) public userPowerUpHistory;

    struct AirDropHistory {
        uint256 amount;
        uint256 day;
        uint256 time;
        address to;
    }
    mapping(address =>  mapping(uint256 => AirDropHistory[])) public userAirDropHistory;
    mapping(address =>  mapping(uint256 => AirDropHistory[])) public referralAirDropHistory;

    struct UserTeamInfo {
        uint256 totalReferralPowerUpUnitAmount; 
        uint256 totalActiveReferralPowerUpUnitAmount; 
        uint256 teamPowerUpMonth; 
        uint256 teamPowerUpBlockNumber; 
        uint256 teamPowerUpRemainingBlocks; 
        uint256 referralPowerUp;
        uint256 referralClaimed;
        uint256 vestingClaimed;
    }
    mapping(address => mapping (uint256 => mapping (uint256 => UserTeamInfo))) public userTeamDetails;

    event AirDropTimeSet(bool airDropStart);
    event DailyPowerUpUpdated(uint256 month, uint256 newAmount);
    event IceptNow(address indexed _user, address indexed referrer);
    event MilestoneUpdateFailed(address indexed user, uint256 unit);
    event PowerUp(address indexed _user, uint256 amount, uint256 unit);
    event RemainingUnitCap(address indexed _user, uint256 unit, uint256 amount);
    event MilestoneCallFailed(string functionName, address user, uint256 amount);
    event MilestoneUpdated(address indexed oldMilestone, address indexed _ZyloPowerUpMilestone);
    event EmergencyTokenWithdrawal(address indexed token, uint256 amount, address indexed executedBy);
    event SelfRequirementUpdated(uint256 indexed index, uint256 sparkup, uint256 flicker, uint256 ai, uint256 apex, uint256 universe);
    event TeamRequirementUpdated(uint256 indexed index, uint256 spark, uint256 flicker, uint256 ai, uint256 apex, uint256 universe, uint256 totalActiveUnits);
    
    constructor(address _token, address _inceptRootAddress) {

        require(_token != address(0), "Token address cannot be zero");
        require(_inceptRootAddress != address(0), "Root address cannot be zero");
        require(_token.code.length > 0, "Token address has no contract code");

        token = IERC20(_token);
        inceptStartTime = block.timestamp;
        inceptRootAddress = _inceptRootAddress;
        uint256 _id = nextUserId;
        getZyloIDtoaddress[_id] = inceptRootAddress;
        getAddressToZyloID[inceptRootAddress] = _id;
        nextUserId += 1;

        // Zone 1
        selfReq[0] = ReqSelf(1,0,0,0,0);
        teamRequirements.push(TeamReq(2,0,0,0,0,0));

        // Zone 2
        selfReq[1] = ReqSelf(2,0,0,0,0);
        teamRequirements.push(TeamReq(5,0,0,0,0,0));

        // Zone 3
        selfReq[2] = ReqSelf(0,1,0,0,0);
        teamRequirements.push(TeamReq(10,0,0,0,0,0));

        // Zone 4
        selfReq[3] = ReqSelf(0,1,0,0,0);
        teamRequirements.push(TeamReq(10,1,0,0,0,0));

        // Zone 5
        selfReq[4] = ReqSelf(0,1,0,0,0);
        teamRequirements.push(TeamReq(12,1,0,0,0,0));

        // Zone 6
        selfReq[5] = ReqSelf(0,2,0,0,0);
        teamRequirements.push(TeamReq(15,1,0,0,0,0));

        // Zone 7
        selfReq[6] = ReqSelf(0,0,1,0,0);
        teamRequirements.push(TeamReq(18,2,0,0,0,0));

        // Zone 8
        selfReq[7] = ReqSelf(0,0,1,0,0);
        teamRequirements.push(TeamReq(21,2,0,0,0,0));

        // Zone 9
        selfReq[8] = ReqSelf(0,0,2,0,0);
        teamRequirements.push(TeamReq(25,2,0,0,0,0));

        // Zone 10
        selfReq[9] = ReqSelf(0,0,0,1,0);
        teamRequirements.push(TeamReq(30,3,0,0,0,0));

        airDropPercentage[0] = 12;
        airDropPercentage[1] = 10;
        airDropPercentage[2] = 8;
        airDropPercentage[3] = 7;
        airDropPercentage[4] = 5;
        airDropPercentage[5] = 3;
        airDropPercentage[6] = 1;

        airDropLevelPercentage[0] = 7;
        airDropLevelPercentage[1] = 6;
        airDropLevelPercentage[2] = 5;
        airDropLevelPercentage[3] = 4;
        airDropLevelPercentage[4] = 3;
        airDropLevelPercentage[5] = 2;
        airDropLevelPercentage[6] = 1;

        powerUpPattern = [800, 700, 600, 500, 400, 300, 200, 200, 300, 400, 500, 600, 700, 800];
    }

    function inceptNow(address _inviter, string memory _name) external nonReentrant {
        address _user = msg.sender;
        UserInfo storage callerUser = userDetails[_user];
        bool isReferralValid = (userDetails[_inviter].inceptAddress !=address(0) || _inviter == inceptRootAddress);
        require(isReferralValid, "Invalid referral address");
        require(callerUser.inceptAddress == address(0),"Referrer already assigned");
        uint256 _id = nextUserId;
        nextUserId += 1;
        getZyloIDtoaddress[_id] = _user;
        getAddressToZyloID[_user] = _id;
        callerUser.name = _name;
        callerUser.inceptAddress = _inviter;
        callerUser.registeredTime = block.timestamp;
        updateInviterChain(_user, _inviter);
        totalInspectNowUsers += 1;
        emit IceptNow(_user, _inviter);
    }

    function updateInviterChain(address _user, address _inviter) internal {
        for (uint256 level = 0; level < chainLength; level++) {
            if (_inviter != address(0)) {
                inceptNodeAddress[_inviter][level][inceptCount[_inviter][level]] = _user;
                inceptCount[_inviter][level] += 1;
                userDetails[_inviter].TotalTeamUnderIncept += 1;
                if (_inviter == inceptRootAddress) break;
                _inviter = userDetails[_inviter].inceptAddress;
            } else {
                break;
            }
        } 
    }

    function removeFromWhitelist(address user, uint256 unit) external onlyOwner {
        require(isWhitelisted[unit][user], "Not whitelisted");

        uint256 index = whitelistIndex[unit][user];
        uint256 lastIndex = whitelistArray[unit].length - 1;

        if (index != lastIndex) {
            address lastUser = whitelistArray[unit][lastIndex];
            whitelistArray[unit][index] = lastUser;
            whitelistIndex[unit][lastUser] = index;
        }

        whitelistArray[unit].pop();
        delete whitelistIndex[unit][user];
        isWhitelisted[unit][user] = false;
        require(whitelistCount[unit] > 0, "Whitelist count underflow");
        whitelistCount[unit]--;
    }

    function getWhitelistCount(uint256 unit) external view returns (uint256) {
        return whitelistArray[unit].length;
    }

    function getWhitelistAddressSafe(uint256 unit, uint256 index) external view returns (address user, bool valid) {
        if (index < whitelistArray[unit].length) {
            return (whitelistArray[unit][index], true);
        } else {
            return (address(0), false);
        }
    }

    function whitelistPowerUp(address _user, uint256 _amount) external onlyOwner {

        require(_user != address(0), "Zero address");
        UserInfo storage currentUser = userDetails[_user];
        require(currentUser.inceptAddress != address(0), "Register first");
        require(_amount >= minimumUnitToken, "Minimum 1e18");

        (uint256 unit, bool allowed) = powerUpUnitSelect(_user, _amount);
        require(allowed, "Unit not allowed");

        require(currentUser.powerUPTotalToken == 0,"Must be new address");

        require(!isWhitelisted[unit][_user], "Already whitelisted");
        require(whitelistCount[unit] < MAX_WHITELIST, "Unit whitelist full");

        // whitelist add
        isWhitelisted[unit][_user] = true;
        whitelistIndex[unit][_user] = whitelistArray[unit].length;
        whitelistArray[unit].push(_user);
        whitelistCount[unit]++;
        token.safeTransferFrom(msg.sender, address(this), _amount);
        internalPowerUp(_user, _amount, unit);
    }

    function powerUp(uint256 _amount) external nonReentrant {
        address _user = msg.sender;
        UserInfo storage currentUser = userDetails[_user];
        require(currentUser.inceptAddress != address(0), "Register first");
        require(_amount >= minimumUnitToken, "Token amount must be greater then or equal to 1e18");
        (uint256 _unit,bool _bool) = powerUpUnitSelect(_user, _amount);
        require(_bool, "Sorry, unit not Allowed");
        token.safeTransferFrom(_user, address(this), _amount);
        internalPowerUp(_user, _amount, _unit);
    }

    function internalPowerUp(address _user, uint256 _amount, uint256 _unit) internal {
        UserInfo storage currentUser = userDetails[_user];

        if(currentUser.powerUPTotalToken == 0){
            userDetails[currentUser.inceptAddress].countDirectIncept += 1;
            totalPowerUpUsers += 1;
        }

        userPowerUpHistory[_user][_unit].push(powerUpHistory({
            amount: _amount,
            time: block.timestamp
        }));

        totalPowerUpToken += _amount;
        totalActivePowerUpToken += _amount;
        currentUser.powerUPTotalToken += _amount;

        (uint256 _month, uint256 _blockNumber, uint256 _remainingBlocks, uint256 _week, uint256 _day) = getBlockDetails();
        checkUnitAdjustPowerUp(_user, _unit, _amount, _month, _blockNumber, _remainingBlocks);

        updateInviterPowerUp(_user, _month, _blockNumber, _remainingBlocks);

        if (_user != currentUser.inceptAddress) {
            updateInviterPowerUp(currentUser.inceptAddress, _month, _blockNumber, _remainingBlocks);
        }
        _safeMilestoneUpdate(_user, _amount, _month, _week, _day);
        if(token.balanceOf(address(this)) >= _amount) {
            _forwardToMilestone(_amount, _user);
        }

        if(_day >= dayReqOnStart && _month >= currentMonth && dailyPowerUpAmount[_month] == 0){
            updatePowerUp(_month);
        }

        if(airDropStart || _day < dayReqOnStart){
            uint256 value = (_amount *  airDropPercentage[_day] / levelBaseDivider);
            airDropAmount[_user][_unit] += value; 
            userAirDropHistory[_user][_unit].push(AirDropHistory({
                amount: value,
                day: _day,
                time: block.timestamp,
                to: _user
            }));

            uint256 valueInviter = (_amount *  airDropLevelPercentage[_day] / levelBaseDivider);
            airDropAmount[currentUser.inceptAddress][_unit] += valueInviter; 
            referralAirDropHistory[currentUser.inceptAddress][_unit].push(AirDropHistory({
                amount: valueInviter,
                day: _day,
                time: block.timestamp,
                to: _user
            }));
        }

        emit PowerUp(_user, _amount, _unit);
    }

    function _safeMilestoneUpdate(
        address _user,
        uint256 _amount,
        uint256 _month,
        uint256 _week,
        uint256 _day
    ) internal {
        address milestone = address(ZyloPowerUpMilestone);
        if (milestone == address(0)) return;

        try ZyloPowerUpMilestone.updateMilestoneReq(_user) {
        } catch {
            emit MilestoneCallFailed("updateMilestoneReq", _user, _amount);
        }

        try ZyloPowerUpMilestone.updateTopPowerUP(_user, _amount, _month, _week, _day) {
        } catch {
            emit MilestoneCallFailed("updateTopPowerUP", _user, _amount);
        }

        try ZyloPowerUpMilestone.updateTopPowerUpIncept(_user, _amount, _month, _week, _day) {
        } catch {
            emit MilestoneCallFailed("updateTopPowerUpIncept", _user, _amount);
        }
    }

    function _forwardToMilestone(uint256 _amount, address _user) internal {
        address milestone = address(ZyloPowerUpMilestone);
        if (milestone == address(0)) return;

        try token.transfer(milestone, _amount) returns (bool success) {
            if (!success) {
                emit MilestoneCallFailed("tokenTransferFailed", _user, _amount);
            }
        } catch {
            emit MilestoneCallFailed("tokenTransferError", _user, _amount);
        }
    }

    function powerUpUnitSelect(address _user,uint256 amount) public view returns (uint256, bool) {
        if (amount >= 1e18 && amount <= getUnitMax[0]) {
            return (0, true); // Range 1 → 10,000
        } 
        else if (amount > getUnitMax[0] && amount <= getUnitMax[1]) {
            return (1, true); // Range 10,001 → 50,000
        } 
        else if (amount > getUnitMax[1] && amount <= getUnitMax[2]) {
            return (2, true); // Range 50,001 → 100,000
        } 
        else if (amount > getUnitMax[2] && amount<= getUnitMax[3]) {
            return (3, true); // Range 100,001+
        }
        else if (amount > getUnitMax[3] && amount <= getUnitMax[4]) {
            return (4, true); // Range 100,001+
        }else if (amount > getUnitMax[4]) {
            for (uint256 i = 0; i < 5; i++) {
                if (userPowerUpDetails[_user][i].length == 0) {
                    return (5, false);
                }
            }
            return (5,true); // Range 100,001+
        }
        revert("Invalid amount");
    }

    function checkUnitAdjustPowerUp(address _user, uint256 _unit, uint256 _amount, uint256 _month, uint256 _blockNumber, uint256 _remainingBlocks) internal returns (uint256) {
        uint256 unitMax = getUnitMax[_unit];
        uint256 index = currentUnitCN[_user][_unit];
        totalUnitPowerUp[_user][_unit] += _amount;
        // If no entry yet → create first
        if (userPowerUpDetails[_user][_unit].length == 0) {
            userPowerUpDetails[_user][_unit].push(
                powerUpDetails({
                    powerUpToken: _amount,
                    powerUpActiveToken:_amount,
                    powerUpTime: block.timestamp,
                    powerUpMonth: _month,
                    powerUpBlock: _blockNumber,
                    powerUpRemainingBlock: _remainingBlocks,
                    assetsNo: getNextAsset(_user),
                    unitAssetX: powerUpUnitX[_unit],
                    totalpowerUp: 0,
                    selfClaimed: 0,
                    unPowerUp: false
                })
            );
            userUnitCountofSelf[_user][_unit] += 1;
            updateUnitTeam(_user, _unit);
            return 0;
        }

        powerUpDetails storage pup = userPowerUpDetails[_user][_unit][index];

        // If unPowerUp OR already full → move to next index
        if (pup.unPowerUp || pup.powerUpToken >= unitMax) {
            index += 1;
            currentUnitCN[_user][_unit] = index;

            userPowerUpDetails[_user][_unit].push(
                powerUpDetails({
                    powerUpToken: _amount,
                    powerUpActiveToken:_amount,
                    powerUpTime: block.timestamp,
                    powerUpMonth: _month,
                    powerUpBlock: _blockNumber,
                    powerUpRemainingBlock: _remainingBlocks,
                    assetsNo: getNextAsset(_user),
                    unitAssetX: powerUpUnitX[_unit],
                    totalpowerUp: 0,
                    selfClaimed: 0,
                    unPowerUp: false
                })
            );
            userUnitCountofSelf[_user][_unit] += 1;
            updateUnitTeam(_user, _unit);
            return index;
        }

        // ✅ Can be filled in same index
        uint256 available = unitMax - pup.powerUpToken;

        if (_amount <= available) {
            // Full amount fits
            pup.totalpowerUp = getSelfPowerUpbyUnitIndex(_user, _unit, index);
            pup.powerUpToken += _amount;
            pup.powerUpActiveToken  += _amount;
            pup.powerUpTime = block.timestamp;
            pup.powerUpMonth = _month;
            pup.powerUpBlock = _blockNumber;
            pup.powerUpRemainingBlock = _remainingBlocks;
            return index;
        } else {
            // Partial fill + overflow
            pup.totalpowerUp = getSelfPowerUpbyUnitIndex(_user, _unit, index);
            pup.powerUpToken = unitMax;
            pup.powerUpActiveToken  += available;
            pup.powerUpTime = block.timestamp;
            pup.powerUpMonth = _month;
            pup.powerUpBlock = _blockNumber;
            pup.powerUpRemainingBlock = _remainingBlocks;

            uint256 remaining = _amount - available;
            if( remaining > 0){
                index += 1;
                currentUnitCN[_user][_unit] = index;

                userPowerUpDetails[_user][_unit].push(
                    powerUpDetails({
                        powerUpToken: remaining,
                        powerUpActiveToken: remaining,
                        powerUpTime: block.timestamp,
                        powerUpMonth: _month,
                        powerUpBlock: _blockNumber,
                        powerUpRemainingBlock: _remainingBlocks,
                        assetsNo: getNextAsset(_user),
                        unitAssetX: powerUpUnitX[_unit],
                        totalpowerUp: 0,
                        selfClaimed: 0,
                        unPowerUp: false
                    })
                );
                userUnitCountofSelf[_user][_unit] += 1;
                updateUnitTeam(_user, _unit);
            }
            return index;
        }
    }

    function getBlockDetails() public view returns(uint256 month, uint256 blockNumber, uint256 remainingBlocks, uint256 week, uint256 day){
        if (block.timestamp < inceptStartTime) {
            return (0, 0, 0, 0, 0);
        }
        // Month
        uint256 elapsed = block.timestamp - inceptStartTime;
        month = elapsed / secondsInOneMonth;
        // Day
        week  = elapsed / secondsInOneWeek;
        day = elapsed / secondsInOneDay;

        blockNumber = elapsed / blockSecond;

        if(day < dayReqOnStart){
            blockNumber = secondsInOneDay * dayReqOnStart;
        }
        uint256 blocksInMonth   = secondsInOneMonth / blockSecond;
        remainingBlocks = blocksInMonth - (blockNumber % blocksInMonth);
    }

    function getNextAsset(address _user) internal returns (uint256) {
        uint256 current = userAssetIndex[_user];
        bool directionUp = userDirectionUp[_user];

        if (current == 0) {
            userAssetIndex[_user] = 1;
            userDirectionUp[_user] = true;
            return 1;
        }

        if (directionUp) {
            if (current == 15) {
                userDirectionUp[_user] = false;
                return 15;
            } else {
                current += 1;
            }
        } else {
            if (current == 1) {
                userDirectionUp[_user] = true;
                return 1;
            } else {
                current -= 1;
            }
        }

        userAssetIndex[_user] = current;
        return current;
    }

    function updateUnitTeam(address _user, uint256 unit) internal {
        address _inviter = userDetails[_user].inceptAddress;
        for (uint256 level = 0; level < chainLength; level++) {
            if (_inviter != address(0)) {
                userUnitCountofTeam[_inviter][unit] += 1;
                if(level < 3){
                    userMilestoneCount[_inviter][unit] += 1;
                    try ZyloPowerUpMilestone.updateMilestoneReq(_inviter) {
                    } catch {
                        emit MilestoneUpdateFailed(_inviter, unit);
                    }
                }
                if(level < 1 && userPowerUpDetails[_inviter][unit].length > 0){
                    powerUpDetails storage c = userPowerUpDetails[_inviter][unit][0];
                    uint256 month = (block.timestamp - c.powerUpTime) / secondsInOneMonth;
                    userUnitCountofTeamWhite[_inviter][unit][month] += 1;
                }
                if (_inviter == inceptRootAddress) break;
                _inviter = userDetails[_inviter].inceptAddress;
            } else {
                break;
            }
        } 
    }

    function updateInviterPowerUp(address _user, uint256 _month, uint256 _blockNumber, uint256 _remainingBlocks) internal {
        for (uint256 level = 0; level < chainLength; level++) {
            // Already unlocked → skip
            if (powerUpLevelUnLock[_user][level]) continue;
            // Check personal requirement
            ReqSelf memory s = selfReq[level];

            if (getPowerUpLength(_user, 0) < s.sparkup)  continue;
            if (getPowerUpLength(_user, 1) < s.flicker)  continue;
            if (getPowerUpLength(_user, 2) < s.ai)       continue;
            if (getPowerUpLength(_user, 3) < s.apex)     continue;
            if (getPowerUpLength(_user, 4) < s.universe) continue;

            TeamReq memory req = teamRequirements[level];
            // Check team requirements
            if (userUnitCountofTeam[_user][0] < req.Spark)    continue; // Spark = unit 0
            if (userUnitCountofTeam[_user][1] < req.Flicker)  continue; // Flicker = unit 1
            if (userUnitCountofTeam[_user][2] < req.AI)       continue; // AI = unit 2
            if (userUnitCountofTeam[_user][3] < req.Apex)     continue; // Apex = unit 3
            if (userUnitCountofTeam[_user][4] < req.Universe) continue; // Apex = unit 3

            // Check total required units
            uint256 totalTeamUnits =
                userUnitCountofTeam[_user][0] +
                userUnitCountofTeam[_user][1] +
                userUnitCountofTeam[_user][2] +
                userUnitCountofTeam[_user][3] +
                userUnitCountofTeam[_user][4];

            if (totalTeamUnits < req.totalActiveUnits) continue;

            // Unlock level
            powerUpLevelUnLock[_user][level] = true;
            powerUpLevelUnLockTime[_user][level] = block.timestamp;

            for(uint256 _unit = 0; _unit < 6 ; _unit++) {
                UserTeamInfo storage currentUserTeam = userTeamDetails[_user][_unit][level];
                currentUserTeam.teamPowerUpMonth = _month;
                currentUserTeam.teamPowerUpBlockNumber = _blockNumber;
                currentUserTeam.teamPowerUpRemainingBlocks = _remainingBlocks;
            }
        }
    }

    function getPowerUpLength(address _user, uint256 unit) public view returns (uint256) {
        return userPowerUpDetails[_user][unit].length;
    }

    function getPowerUpHistoryLength(address _user, uint256 unit) public view returns (uint256) {
        return userPowerUpHistory[_user][unit].length;
    }

    function getMilestoneCount(address _user, uint256 unit) public view returns (uint256) {
        return userMilestoneCount[_user][unit];
    }

    function getReferralAirDropHistoryLength(address user, uint256 unit) external view returns (uint256) {
        return referralAirDropHistory[user][unit].length;
    }

    function getUserAirDropHistoryLength(address user, uint256 unit) external view returns (uint256) {
        return userAirDropHistory[user][unit].length;
    }
    
    function updatePowerUp(uint256 _month) internal returns (uint256 totalAmount, uint256 amount) {
    
        uint256 length = powerUpPattern.length;
        require(length > 0, "Pattern not set");

        uint256 step = _month % length;
        amount = powerUpPattern[step];

        currentMonth = _month;

        if (totalActivePowerUpToken == 0) {
            dailyPowerUpAmount[_month] = 0;
            return (0, amount);
        }

        dailyPowerUpAmount[_month] = ((((totalActivePowerUpToken * (amount * 1e15)) / baseDivider) / secondsInOneMonth) / totalActivePowerUpToken);

        return (dailyPowerUpAmount[_month], amount);
    }

    /////////////////////////  Team Power Up /////////////////////////////////////

    function calculationReferralPowerUp(address _user, uint256 _unit) public view returns (uint256 _powerup, uint256 _claimed) {
        for(uint256 level = 0 ; level < chainLength ; level++) {
            UserTeamInfo storage t = userTeamDetails[_user][_unit][level];
            _powerup += t.referralPowerUp;
            _claimed += t.referralClaimed;
        }
    }

    function getTotalReferralPowerUp(address _user, uint256 _unit) public view returns(uint256 _powerup){
        (_powerup,) = calculationReferralPowerUp(_user, _unit);
    }

    function currentReferralPowerUp(address _user, uint256 _unit) public view returns(uint256 _powerup){
        (uint256 powerup, uint256 _claimed) = calculationReferralPowerUp(_user, _unit);
        if (powerup <= _claimed) return 0;
        return (powerup - _claimed);
    }

    //////////////////////////// Self Power Up //////////////////////////////////////////

    function getSelfPowerUpbyUnitIndex(address _user, uint256 unit, uint256 _index) public view returns (uint256 _powerup) {
        powerUpDetails storage c = userPowerUpDetails[_user][unit][_index];
        (uint256 month, uint256 blockNumber,,,) = getBlockDetails();
        uint256 tokenAmount = c.powerUpToken;
        uint256 activeTokenAmount = c.powerUpActiveToken;
        uint256 daily_powerup = dailyPowerUpAmount[c.powerUpMonth];

        if (c.unPowerUp) {
            return c.totalpowerUp;
        }

        if (month == c.powerUpMonth) {
            uint256 dBlock = blockNumber - c.powerUpBlock;
            _powerup = (dBlock * activeTokenAmount * daily_powerup) / 1e18;
        } else if (month > c.powerUpMonth) {
            _powerup = (c.powerUpRemainingBlock * activeTokenAmount * daily_powerup) / 1e18;
        }
        _powerup += c.totalpowerUp;
        uint256 _unitAssetX = checkAssetX(unit, c.powerUpTime, _user);
        if (_powerup > ((tokenAmount * _unitAssetX) / 100)) {
            _powerup = ((tokenAmount * _unitAssetX) / 100);
        }
        return _powerup;
    }

    function checkAssetX(uint256 unit, uint256 _powerUpTime, address _user) public view returns (uint256) {

        // safety check
        if (unit >= powerUpUnitX.length) {
            return 0;
        }

        uint256 elapsed = block.timestamp - _powerUpTime;
        uint256 day = elapsed / secondsInOneDay;

        // unit 4 condition (same logic)
        if (unit == 4 && day <= 30) {
            return 350;
        }

        // unit 5 condition (all units active)
        if (
            unit == 5 &&
            userUnitCountofSelf[_user][0] > 0 &&
            userUnitCountofSelf[_user][1] > 0 &&
            userUnitCountofSelf[_user][2] > 0 &&
            userUnitCountofSelf[_user][3] > 0 &&
            userUnitCountofSelf[_user][4] > 0 &&
            userUnitCountofSelf[_user][5] > 0
        ) {
            return 400;
        }

        return powerUpUnitX[unit];
    }

    function currentSelfPowerUpbyUnitIndex(address _user, uint256 _unit, uint256 _index) public view returns (uint256 _powerup) {
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        uint256 gross = getSelfPowerUpbyUnitIndex(_user, _unit, _index);
        if (gross <= c.selfClaimed) return 0;
        return gross - c.selfClaimed;
    }

    function getTotalSelfPowerUp(address _user, uint256 _unit) public view returns (uint256 _powerup) {
        uint256 length = userPowerUpDetails[_user][_unit].length;
        for (uint256 i = 0; i < length; i++) {
            _powerup += getSelfPowerUpbyUnitIndex(_user, _unit, i);
        }
    }

    function currentSelfPowerUp(address _user, uint256 _unit) public view returns (uint256 _powerup) {
        uint256 length = userPowerUpDetails[_user][_unit].length;
        for (uint256 i = 0; i < length; i++) {
            _powerup += currentSelfPowerUpbyUnitIndex(_user, _unit, i);
        }
    }

    /////////////////////////   ClaimX /////////////////////////////////////////

    function getPerformanceMultiplier(address _user, uint256 _unit, uint256 _index) public view returns(uint256 _percentage) {

        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        uint256 month = (block.timestamp - c.powerUpTime) / secondsInOneMonth;

        // -------- Month 1 --------
        require(month > 0, "Sorry, you can not claim");
        require(c.powerUpActiveToken > 0, "No active power");

        if (month >= 1) {
            if (userUnitCountofTeamWhite[_user][_unit][0] < 10) {
                return 100;
            }
        }

        // -------- Month 2 --------
        if (month >= 2) {
            if (userUnitCountofTeamWhite[_user][_unit][1] < 7) {
                return 50;
            }
        }

        // -------- Month 3 --------
        if (month >= 3) {
            if (userUnitCountofTeamWhite[_user][_unit][2] < 5) {
                return 30;
            }
        }

        return 0;
    }

    function getActiveIndexOptional(address _user, uint256 _unit) public view returns (bool found, uint256 index) {
        uint256 len = userPowerUpDetails[_user][_unit].length;
        for (uint256 i = 0; i < len; i++) {
            powerUpDetails storage c = userPowerUpDetails[_user][_unit][i];
            if (!c.unPowerUp && c.powerUpActiveToken > 0) {
                return (true, i);
            }
        }
        return (false, 0); // no active index
    }

    function getReferralPowerIfActive(address _user, uint256 _unit, uint256 _index) public view returns (uint256) {
        (bool activeFound, uint256 activeIndex) = getActiveIndexOptional(_user, _unit);
        if (activeFound && _index == activeIndex) {
            return currentReferralPowerUp(_user, _unit);
        }
        return 0;
    }

    // ---------------------- CLAIM ENTRY ----------------------
    function claimSelfPowerUnit(uint256 _unit, uint256 _index) external nonReentrant {
        require(_unit < 6, "Invalid unit");
        address _user = msg.sender;

        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        require(_index < userPowerUpDetails[_user][_unit].length, "Invalid index");
        require(!c.unPowerUp && c.powerUpToken > 0, "Index completed or not available");

        uint256 self_powerup = currentSelfPowerUpbyUnitIndex(_user, _unit, _index);
        uint256 referral_powerup = getReferralPowerIfActive(_user, _unit, _index);

        _internalClaim(_user, _unit, _index, self_powerup, referral_powerup);
    }

    // ---------------------- INTERNAL CLAIM ----------------------
    function _internalClaim(
        address _user,
        uint256 _unit,
        uint256 _index,
        uint256 self_powerup,
        uint256 referral_powerup
    ) internal {
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];

        uint256 alreadyClaimed = checkClaimedUnitAmount[_user][_unit][_index];
        uint256 _unitAssetX = checkAssetX(_unit, c.powerUpTime, _user);
        uint256 maxCap = (c.powerUpToken * _unitAssetX) / 100;
        uint256 total_powerup = self_powerup + referral_powerup;
        uint256 remainingCap = maxCap > alreadyClaimed ? maxCap - alreadyClaimed : 0;

        require(remainingCap > 0, "Max cap reached");

        // Update referral levels
        updateReferralPowerUpLevel(_user, _unit, _index, c.assetsNo);

        // Compute claim amount (cap to remainingCap)
        uint256 claimAmount = total_powerup > remainingCap ? remainingCap : total_powerup;
        checkClaimedUnitAmount[_user][_unit][_index] += claimAmount;

        // Record claim history
        userClaimHistory[_user][_unit].push(claimHistory({
            amount: claimAmount,
            time: block.timestamp,
            assetsNo: c.assetsNo
        }));

        // Update PU stats
        updateSelfPU(_user, _unit, _index);
        updateReferralPU(_user, _unit);

        // --- SELF CLAIM & VESTING ---
        _processSelfClaim(_user, _unit, _index, self_powerup, _unitAssetX);

        // --- REFERRAL CLAIM & UNIT COMPLETION ---
        _processReferralAndCompletion(
            _user,
            _unit,
            _index,
            claimAmount,
            self_powerup,
            total_powerup,
            maxCap,
            alreadyClaimed
        );
    }

    // ---------------------- SELF CLAIM ----------------------
    function _processSelfClaim(
        address _user,
        uint256 _unit,
        uint256 _index,
        uint256 self_powerup,
        uint256 _unitAssetX
    ) internal {
        if (self_powerup == 0) return;

        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];

        // Vesting for whitelisted first index
        uint256 instantAmount = self_powerup;
        if (isWhitelisted[_unit][_user] && _index == 0) {
            uint256 vestingPercent = getPerformanceMultiplier(_user, _unit, _index);
            uint256 vestingAmount = (self_powerup * vestingPercent) / 100;
            instantAmount = self_powerup - vestingAmount;
            updateOtherWhiteListed(_user, _unit, vestingAmount, c.assetsNo);
        }

        // --- Burn active tokens safely ---
        uint256 oldActive = c.powerUpActiveToken;
        uint256 burnToken = (self_powerup * 100) / _unitAssetX;

        burnToken = burnToken > oldActive ? oldActive : burnToken;

        c.powerUpActiveToken = oldActive - burnToken;
        totalActivePowerUpToken -= burnToken; // safe, never double-count
        c.selfClaimed += self_powerup;
        totalSelfClaimInUnit[_user][_unit] += instantAmount;
    }

    // ---------------------- REFERRAL & COMPLETION ----------------------
    function _processReferralAndCompletion(
        address _user,
        uint256 _unit,
        uint256 _index,
        uint256 claimAmount,
        uint256 self_powerup,
        uint256 total_powerup,
        uint256 maxCap,
        uint256 alreadyClaimed
    ) internal {
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];

        // --- Handle referral claims ---
        if (claimAmount > self_powerup) {
            uint256 referralClaim = claimAmount - self_powerup;
            total_powerup -= referralClaim;
            totalTeamClaimInUnit[_user][_unit] += referralClaim;

            if (total_powerup > 0) {
                totalTeamVestingClaimInUnit[_user][_unit] += total_powerup;
                userVestingClaimHistory[_user][_unit].push(claimHistory({
                    amount: total_powerup,
                    time: block.timestamp,
                    assetsNo: c.assetsNo
                }));
            }
        }

        // --- Mark unit as completed safely ---
        if (alreadyClaimed + claimAmount >= maxCap) {
            c.unPowerUp = true;

            uint256 remainingActive = c.powerUpActiveToken;
            if (remainingActive > 0) {
                totalActivePowerUpToken -= remainingActive; // only remaining active
                c.powerUpActiveToken = 0;
            }

            updateUnitTeamN(_user, _unit);
        }

        emit RemainingUnitCap(_user, _unit, claimAmount);
    }

    function updateOtherWhiteListed(address _user, uint256 _unit, uint256 vestingAmount, uint256 _assetsNo) internal {
        if(vestingAmount > 0){
            userVestingWhiteListedHistory[_user][_unit].push(claimHistory({
                amount: vestingAmount,
                time: block.timestamp,
                assetsNo: _assetsNo
            }));
        }
    }

    function updateUnitTeamN(address _user, uint256 unit) internal {
        require(userUnitCountofSelf[_user][unit] > 0, "Self count underflow");
        userUnitCountofSelf[_user][unit] -= 1;
        address _inviter = userDetails[_user].inceptAddress;
        for (uint256 level = 0; level < chainLength; level++) {
            if (_inviter != address(0)) {
                    require(userUnitCountofTeam[_inviter][unit] > 0, "Team count underflow");
                    userUnitCountofTeam[_inviter][unit] -= 1;
                if(level < 3){
                    require(userMilestoneCount[_inviter][unit] > 0, "Milestone count underflow");
                    userMilestoneCount[_inviter][unit] -= 1;
                }
                if (_inviter == inceptRootAddress) break;
                _inviter = userDetails[_inviter].inceptAddress;
            } else {
                break;
            }
        } 
    }

    function updateSelfPU(address _user, uint256 _unit, uint256 _index) internal {
        (uint256 _month, uint256 _blockNumber,uint256 _remainingBlocks,,uint256 _day) = getBlockDetails();
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        c.totalpowerUp = getSelfPowerUpbyUnitIndex(_user, _unit, _index);
        c.powerUpMonth = _month;
        c.powerUpBlock = _blockNumber;
        c.powerUpRemainingBlock = _remainingBlocks;
        if(_day > dayReqOnStart && _month >= currentMonth && dailyPowerUpAmount[_month] == 0){
            updatePowerUp(_month);
        }
    }

    function updateReferralPU(address _user, uint256 _unit) internal {
        for(uint256 level = 0 ; level < chainLength ; level++) {
            UserTeamInfo storage t = userTeamDetails[_user][_unit][level];
            t.referralClaimed += (t.referralPowerUp - t.referralClaimed);
        }
    }

    function updateReferralPowerUpLevel(address _user, uint256 _unit, uint256 _index, uint256 _assetsNo) internal { 
        (uint256 _currentMonth, uint256 _currentBlock,,,) = getBlockDetails();
        UserInfo storage currentUser = userDetails[_user];
        address _inviter = currentUser.inceptAddress;      

        for (uint256 level = 0; level < chainLength; level++) {
            if (_inviter != address(0)) {
                if(powerUpLevelUnLock[_inviter][level]) {
                    UserTeamInfo storage t = userTeamDetails[_inviter][_unit][level];
                    uint256 _powerup = calculationReferralPowerUpIndex(_inviter, _user, _unit, level, _index, _currentMonth, _currentBlock);
                    uint256 value = (_powerup *  powerUpLevelPercentages[level] / levelBaseDivider);
                    bool sendToVesting = hasActivePowerUp(_inviter, _unit);

                    if(sendToVesting){
                        t.referralPowerUp += value;
                    }else{
                        totalTeamVestingClaimInUnit[_inviter][_unit] += value;
                        userVestingClaimHistory[_inviter][_unit].push(claimHistory({
                            amount: value,
                            time: block.timestamp,
                            assetsNo: _assetsNo
                        }));
                    }
                }
                if (_inviter == inceptRootAddress) break;
                    _inviter = userDetails[_inviter].inceptAddress;
            } else {
                break;
            }
        }
    }

    function hasActivePowerUp(address _user, uint256 _unit) internal view returns (bool) {
        uint256 len = userPowerUpDetails[_user][_unit].length;

        for (uint256 i = 0; i < len; i++) {
            if (!userPowerUpDetails[_user][_unit][i].unPowerUp && userPowerUpDetails[_user][_unit][i].powerUpActiveToken > 0) {
                return true;
            }
        }
        return false;
    }

    function calculationReferralPowerUpIndex(address _inviter, address _user, uint256 _unit, uint256 level, uint256 _index, uint256 _currentMonth, uint256 _currentBlock) public view returns (uint256 _powerup) {

        UserTeamInfo storage t = userTeamDetails[_inviter][_unit][level];
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];

        uint256 activeTokenAmount = c.powerUpActiveToken;
        uint256 daily_powerup = dailyPowerUpAmount[c.powerUpMonth];

        uint256 startMonth;
        uint256 startBlock;
        uint256 remainingBlocks;

        // START POINT DECISION
        if (t.teamPowerUpMonth > c.powerUpMonth) {
            return 0;
        } else if (t.teamPowerUpMonth < c.powerUpMonth) {
            // powerUp baad me hua
            startMonth = c.powerUpMonth;
            startBlock = c.powerUpBlock;
            remainingBlocks = c.powerUpRemainingBlock;

        } else {
            // same month
            startMonth = c.powerUpMonth;

            if (t.teamPowerUpBlockNumber > c.powerUpBlock) {
                startBlock = t.teamPowerUpBlockNumber;
                remainingBlocks = t.teamPowerUpRemainingBlocks;
            } else {
                startBlock = c.powerUpBlock;
                remainingBlocks = c.powerUpRemainingBlock;
            }
        }
        uint256 powerup = 0;
        // CURRENT MONTH
        if (_currentMonth == startMonth) {
            if (_currentBlock > startBlock) {
                uint256 dBlock = _currentBlock - startBlock;
                if (dBlock > remainingBlocks) {
                    dBlock = remainingBlocks;
                }
                powerup = (dBlock * activeTokenAmount * daily_powerup) / 1e18;
            }
        }
        // NEXT MONTHS
        else if (_currentMonth > startMonth) {
            powerup = (remainingBlocks * activeTokenAmount * daily_powerup) / 1e18;
        }

        _powerup = internalCheck(_user, _unit, _index, powerup);
    }

    function internalCheck(address _user, uint256 _unit, uint256 _index, uint256 powerup) internal view returns (uint256 _powerup) {
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        uint256 tokenAmount = c.powerUpToken;
        powerup += c.totalpowerUp;
        // MAX CAP
        uint256 unitAssetX = checkAssetX(_unit, c.powerUpTime, _user);
        uint256 maxpowerup = (tokenAmount * unitAssetX) / 100;

        if (powerup > maxpowerup) {
            powerup = maxpowerup;
        }
        
        powerup -= c.totalpowerUp;

        uint256 remaing = maxpowerup > checkClaimedUnitAmount[_user][_unit][_index] ? maxpowerup - checkClaimedUnitAmount[_user][_unit][_index] : 0;
        if (powerup > remaing) {
            powerup = remaing;
        }
        _powerup = powerup;
    }

    function getReferralPowerUpLevel(address _inviter, uint256 _unit, uint256 _index, uint256 _level, address _user) public view returns (uint256 _powerup){ 
        (uint256 _currentMonth, uint256 _currentBlock,,,) = getBlockDetails();
        if(powerUpLevelUnLock[_user][_level]) {
            uint256 powerup = calculationReferralPowerUpIndex(_user, _inviter, _unit, _level, _index, _currentMonth, _currentBlock);
            _powerup = (powerup *  powerUpLevelPercentages[_level] / levelBaseDivider);
        }
    }

    function getReferralPowerUpLevelPaginated(
        address _user,
        uint256 _unit,
        uint256 _level,
        uint256 start,
        uint256 end
    ) public view returns (uint256 totalPowerUp) {
        uint256 totalUsers = inceptCount[_user][_level];
        if (end > totalUsers) end = totalUsers;

        for (uint256 i = start; i < end; i++) {
            address downlineUser = inceptNodeAddress[_user][_level][i];
            if (downlineUser == address(0)) continue;

            uint256 powerUpLen = getPowerUpLength(downlineUser, _unit);

            for (uint256 index = 0; index < powerUpLen; index++) {
                totalPowerUp += getReferralPowerUpLevel(downlineUser, _unit, index, _level, _user);
            }
        }
    }

    function getUserClaimHistoryLength(address _user, uint256 _unit) public view returns (uint256) {
        return userClaimHistory[_user][_unit].length;
    }

    function getUserVestingClaimHistoryLength(address _user, uint256 _unit) public view returns (uint256) {
        return userVestingClaimHistory[_user][_unit].length;
    }

    function getUserVestingWhiteListedHistoryLength(address _user, uint256 _unit) public view returns (uint256) {
        return userVestingWhiteListedHistory[_user][_unit].length;
    }  

    function setMilestone(address _ZyloPowerUpMilestone) external onlyOwner {
        require(_ZyloPowerUpMilestone != address(0), "M");
        require(_ZyloPowerUpMilestone.code.length > 0, "c");

        address oldMilestone = address(ZyloPowerUpMilestone);
        ZyloPowerUpMilestone = IZyloPowerUpMilestone(_ZyloPowerUpMilestone);

        emit MilestoneUpdated(oldMilestone, _ZyloPowerUpMilestone);
    }
}