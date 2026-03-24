// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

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
    function airDropAmount(address _user, uint256 _uint) external view returns(uint256);
    function inceptStartTime() external view returns(uint256);
    function dailyPowerUpAmount(uint256 _day) external view returns(uint256);
    function dayReqOnStart() external view returns(uint256);
}

contract ZyloPowerUpDrop is Ownable, ReentrancyGuard {

    IZyloPowerUp public immutable ZyloPowerUp;

    uint256 public inceptStartTime;
    uint256 public totalPowerUpAirDropUsers;
    uint256 public totalPowerUpAirDropToken;
    
    uint256 public dayReqOnStart;
    uint256 public constant MAX_UNIT = 6;
    uint256 public constant blockSecond = 1;
    uint256 public immutable secondsInOneDay = 1 days;
    uint256 public immutable secondsInOneWeek = 1 weeks;
    uint256 public immutable secondsInOneMonth = 30 days;

    uint256[6] public powerUpUnitX = [150, 200, 250, 300, 300, 300];
    uint256[6] public getUnitMax = [10000e18, 50000e18, 100000e18, 250000e18, 500000e18, type(uint256).max];

    mapping(address => bool) public userDirectionUp;
    mapping(address => uint256) public userAssetIndex;
    mapping(uint256 => uint256) public powerUpAirDropUser;
    mapping(uint256 => uint256) public powerUpAirDropAmount;
    mapping(address => mapping(uint256 => uint256)) public currentUnitCN;
    mapping(address => mapping(uint256 => uint256)) public userUnitCountofSelf;
    mapping(address => mapping(uint256 => uint256)) public totalSelfClaimInUnit;
    mapping(address => mapping(uint256 => uint256)) public airDropAmountPowerUP;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256))) public checkClaimedUnitAmount;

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

    struct powerUpHistory {
        uint256 amount;
        uint256 time;
    }
    mapping(address =>  mapping(uint256 => powerUpHistory[])) public userPowerUpHistory;

    struct claimHistory {
        uint256 amount;
        uint256 time;
        uint256 assetsNo;
    }
    mapping(address =>  mapping(uint256 => claimHistory[])) public userClaimHistory;

    event PowerUpAirDrop(address indexed _user, uint256 amount, uint256 unit);
    event ClaimSelfAirDrop(address indexed _user, uint256 unit , uint256 amount);
    
    constructor(address _zyloPowerUp) {
        require(_zyloPowerUp != address(0), "Invalid ZyloPowerUp address");
        require(_zyloPowerUp.code.length > 0, "Address is not a contract");

        ZyloPowerUp = IZyloPowerUp(_zyloPowerUp);
        uint256 startTime = ZyloPowerUp.inceptStartTime();
        require(startTime <= block.timestamp, "Incept start time cannot be in future");
        inceptStartTime = startTime;
        dayReqOnStart = ZyloPowerUp.dayReqOnStart();
    }

    function getCurrentAirDropAmount(address _user, uint256 _unit) public view returns(uint256 finalAmount){
         require(_unit < MAX_UNIT, "Invalid unit");
        uint256 _amount1 = ZyloPowerUp.airDropAmount(_user, _unit);
        uint256 _amount2 = airDropAmountPowerUP[_user][_unit];
        finalAmount = _amount1 > _amount2 ?  _amount1 - _amount2 : 0;
    }

    function powerUpAirDrop(uint256 _amount, uint256 _unit) external nonReentrant {
        require(_unit < MAX_UNIT, "Invalid unit");
        address _user = msg.sender;

        uint256 snapshotAmount = ZyloPowerUp.airDropAmount(_user, _unit);
        require(snapshotAmount > 0, "No snapshot available");

        uint256 internalClaimed = airDropAmountPowerUP[_user][_unit];
        uint256 claimable = snapshotAmount > internalClaimed ? snapshotAmount - internalClaimed : 0;
        require(claimable >= _amount && _amount > 0, "Invalid claim amount");

        airDropAmountPowerUP[_user][_unit] += _amount;
        internalPowerUp(_user, _amount, _unit);
    }

    function internalPowerUp(address _user, uint256 _amount, uint256 _unit) internal {
        if(userPowerUpDetails[_user][_unit].length == 0){
            totalPowerUpAirDropUsers += 1;
            powerUpAirDropUser[_unit] += 1;
        }
        userPowerUpHistory[_user][_unit].push(powerUpHistory({
            amount: _amount,
            time: block.timestamp
        }));

        totalPowerUpAirDropToken += _amount;
        powerUpAirDropAmount[_unit] += _amount;
        

        (uint256 _month, uint256 _blockNumber, uint256 _remainingBlocks,,) = getBlockDetails();
        checkUnitAdjustPowerUp(_user, _unit, _amount, _month, _blockNumber, _remainingBlocks);
        emit PowerUpAirDrop(_user, _amount, _unit);
    }

    function checkUnitAdjustPowerUp(address _user, uint256 _unit, uint256 _amount, uint256 _month, uint256 _blockNumber, uint256 _remainingBlocks) internal returns (uint256) {
        uint256 unitMax = getUnitMax[_unit];
        uint256 index = currentUnitCN[_user][_unit];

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
            }
            return index;
        }
    }

    function getBlockDetails() public view returns(uint256 month, uint256 blockNumber, uint256 remainingBlocks, uint256 week, uint256 day){
        // Month
        if(block.timestamp <= inceptStartTime){
        // start time in future → return zeros
            return (0, 0, 0, 0, 0);
        }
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

    function getPowerUpLength(address _user, uint256 unit) public view returns (uint256) {
        require(unit < MAX_UNIT, "Invalid unit");
        return userPowerUpDetails[_user][unit].length;
    }

    function getPowerUpHistoryLength(address _user, uint256 unit) public view returns (uint256) {
        require(unit < MAX_UNIT, "Invalid unit");
        return userPowerUpHistory[_user][unit].length;
    }
    
    function getSelfPowerUpbyUnitIndex(address _user, uint256 unit, uint256 _index) public view returns (uint256 _powerup) {
        powerUpDetails storage c = userPowerUpDetails[_user][unit][_index];
        (uint256 month, uint256 blockNumber,,,) = getBlockDetails();
        uint256 tokenAmount = c.powerUpToken;
        uint256 activeTokenAmount = c.powerUpActiveToken;
        uint256 dailypowerup = ZyloPowerUp.dailyPowerUpAmount(c.powerUpMonth);

        if (c.unPowerUp) {
            return c.totalpowerUp;
        }

        if (month == c.powerUpMonth) {
            uint256 dBlock = blockNumber - c.powerUpBlock;
            _powerup = (dBlock * activeTokenAmount * dailypowerup) / 1e18;
        } else if (month > c.powerUpMonth) {
            _powerup = (c.powerUpRemainingBlock * activeTokenAmount * dailypowerup) / 1e18;
        }
        _powerup += c.totalpowerUp;
        uint256 _unitAssetX = powerUpUnitX[unit];
        if (_powerup > ((tokenAmount * _unitAssetX) / 100)) {
            _powerup = ((tokenAmount * _unitAssetX) / 100);
        }
        return _powerup;
    }

    function currentSelfPowerUpbyUnitIndex(address _user, uint256 _unit, uint256 _index) public view returns (uint256 _powerup) {
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        uint256 gross = getSelfPowerUpbyUnitIndex(_user, _unit, _index);
        if (gross <= c.selfClaimed) return 0;
        return gross - c.selfClaimed;
    }

    function getTotalSelfPowerUpPaginated(address _user, uint256 _unit, uint256 start, uint256 end) public view returns (uint256 _powerup) {
        uint256 length = userPowerUpDetails[_user][_unit].length;
        if(end > length) end = length;
        require(start < end, "Invalid range");

        for (uint256 i = start; i < end; i++) {
            _powerup += getSelfPowerUpbyUnitIndex(_user, _unit, i);
        }
    }

    function currentSelfPowerUp(address _user, uint256 _unit) public view returns (uint256 _powerup) {
        uint256 length = userPowerUpDetails[_user][_unit].length;
        for (uint256 i = 0; i < length; i++) {
            _powerup += currentSelfPowerUpbyUnitIndex(_user, _unit, i);
        }
    }

    function claimSelfAirDrop(uint256 _unit, uint256 _index) external nonReentrant {
        require(_unit < MAX_UNIT, "Invalid unit");
        address _user = msg.sender;
        require(_index < userPowerUpDetails[_user][_unit].length, "Invalid index");
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        require(!c.unPowerUp && c.powerUpToken > 0, "This index already completed or Not Avaiable");
        
        uint256 selfpowerup = currentSelfPowerUpbyUnitIndex(_user, _unit, _index);

        uint256 _unitAssetX = powerUpUnitX[_unit];

        uint256 maxCap = (c.powerUpToken * _unitAssetX) / 100;

        uint256 alreadyClaimed = checkClaimedUnitAmount[_user][_unit][_index];

        uint256 remainingCap = maxCap > alreadyClaimed ? maxCap - alreadyClaimed : 0;

        internalCall( _user,  _unit,  _index,  alreadyClaimed,  maxCap,  remainingCap,  selfpowerup, _unitAssetX);
    }

    function internalCall(
        address _user,
        uint256 _unit,
        uint256 _index,
        uint256 alreadyClaimed,
        uint256 maxCap,
        uint256 remainingCap,
        uint256 selfpowerup,
        uint256 _unitAssetX
    ) internal {
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        require(remainingCap > 0, "Max cap reached");

        // Use capped claim amount
        uint256 claimAmount = selfpowerup;
        if (claimAmount > remainingCap) {
            claimAmount = remainingCap;
        }

        // Update claimed tracking
        checkClaimedUnitAmount[_user][_unit][_index] += claimAmount;
        
        // Record claim history
        userClaimHistory[_user][_unit].push(claimHistory({
            amount: claimAmount,
            time: block.timestamp,
            assetsNo: c.assetsNo
        }));

        // Update self PU stats
        updateSelfPU(_user, _unit, _index);

        c.selfClaimed += claimAmount;

        uint256 burnToken = (claimAmount * 100) / _unitAssetX;
        if (burnToken > c.powerUpActiveToken) {
            burnToken = c.powerUpActiveToken; // cap to avoid underflow
            c.powerUpActiveToken = 0;
        } else {
            c.powerUpActiveToken -= burnToken;
        }

        // Update total self claim
        totalSelfClaimInUnit[_user][_unit] += claimAmount;

        // Mark completed if cap reached
        if (alreadyClaimed + claimAmount >= maxCap) {
            c.unPowerUp = true;
        }

        emit ClaimSelfAirDrop(_user, _unit, claimAmount);
    }

    function updateSelfPU(address _user, uint256 _unit, uint256 _index) internal {
        (uint256 _month, uint256 _blockNumber,uint256 _remainingBlocks,,) = getBlockDetails();
        powerUpDetails storage c = userPowerUpDetails[_user][_unit][_index];
        c.totalpowerUp = getSelfPowerUpbyUnitIndex(_user, _unit, _index);
        c.powerUpMonth = _month;
        c.powerUpBlock = _blockNumber;
        c.powerUpRemainingBlock = _remainingBlocks;
    }

    function getUserClaimHistoryLength(address _user, uint256 _unit) public view returns (uint256) {
        require(_unit < MAX_UNIT, "Invalid unit");
        return userClaimHistory[_user][_unit].length;
    }
}