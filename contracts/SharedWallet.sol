// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract SharedWallet {
    error NotOwner();
    error NotUser();
    error ZeroAddress();
    error AmountZero();
    error InsufficientWalletBalance();
    error ExceedsMonthlyLimit();
    error TransferFailed();

    event Deposit(address indexed from, uint256 amount);
    event UserAdded(address indexed user, uint256 monthlyLimit);
    event UserRemoved(address indexed user);
    event LimitUpdated(address indexed user, uint256 monthlyLimit);
    event Withdraw(address indexed user, uint256 amount);

    address public owner;

    struct UserInfo {
        bool isUser;
        uint256 monthlyLimit;
        uint256 spentThisMonth;
        uint256 lastReset;
    }

    mapping(address => UserInfo) public users;

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier onlyUser() {
        if (!users[msg.sender].isUser) revert NotUser();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    function addUser(address user, uint256 monthlyLimit) external onlyOwner {
        if (user == address(0)) revert ZeroAddress();

        users[user] = UserInfo({
            isUser: true,
            monthlyLimit: monthlyLimit,
            spentThisMonth: 0,
            lastReset: block.timestamp
        });

        emit UserAdded(user, monthlyLimit);
    }

    function removeUser(address user) external onlyOwner {
        if (user == address(0)) revert ZeroAddress();
        delete users[user];
        emit UserRemoved(user);
    }

    function updateMonthlyLimit(address user, uint256 monthlyLimit) external onlyOwner {
        if (!users[user].isUser) revert NotUser();

        _resetIfNewMonth(user);

        users[user].monthlyLimit = monthlyLimit;
        emit LimitUpdated(user, monthlyLimit);
    }

    function withdraw(uint256 amount) external onlyUser {
        if (amount == 0) revert AmountZero();

        _resetIfNewMonth(msg.sender);

        UserInfo storage u = users[msg.sender];

        if (address(this).balance < amount) revert InsufficientWalletBalance();
        if (u.spentThisMonth + amount > u.monthlyLimit) revert ExceedsMonthlyLimit();

        u.spentThisMonth += amount;

        (bool ok, ) = payable(msg.sender).call{value: amount}("");
        if (!ok) revert TransferFailed();

        emit Withdraw(msg.sender, amount);
    }

    function getRemainingLimit(address user) external view returns (uint256) {
        UserInfo memory u = users[user];
        if (!u.isUser) return 0;

        if (_isNewMonth(u.lastReset, block.timestamp)) {
            return u.monthlyLimit;
        }

        if (u.spentThisMonth >= u.monthlyLimit) return 0;
        return u.monthlyLimit - u.spentThisMonth;
    }

    function walletBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function _resetIfNewMonth(address user) internal {
        UserInfo storage u = users[user];

        if (_isNewMonth(u.lastReset, block.timestamp)) {
            u.spentThisMonth = 0;
            u.lastReset = block.timestamp;
        }
    }

    function _isNewMonth(uint256 lastReset, uint256 nowTs) internal pure returns (bool) {
        return nowTs >= lastReset + 30 days;
    }
}
