// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title Vault
 * @author Leon Li
 * @notice A simple share-based vault for managing ERC20 assets
 * @dev This is a Phase 1 implementation focusing on core deposit/withdraw logic
 *
 * KEY CONCEPTS:
 * - Users deposit assets (e.g., DAI) and receive shares
 * - Share price = totalAssets / totalShares
 * - As vault earns yield, share price increases
 * - Users burn shares to withdraw proportional assets
 *
 * FORMULA:
 * Deposit: shares = assets * totalShares / totalAssets
 * Withdraw: assets = shares * totalAssets / totalShares
 */
contract Vault {
    using SafeERC20 for IERC20;

    // ========== State Variables ==========

    /**
     * @notice The underlying asset (e.g., DAI, USDC)
     */
    IERC20 public immutable asset;

    /**
     * @notice Total assets held by the vault
     * @dev This can increase from yield, fees, or donations
     */
    uint256 public totalAssets;

    /**
     * @notice Total shares issued by the vault
     * @dev Represents ownership proportions
     */
    uint256 public totalShares;

    /**
     * @notice Mapping of user address to their share balance
     */
    mapping(address => uint256) public balanceOf;

    // ========== Events ==========

    /**
     * @notice Emitted when assets are deposited
     * @param sender Who initiated the deposit
     * @param owner Who receives the shares
     * @param assets Amount of assets deposited
     * @param shares Amount of shares minted
     */
    event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);

    /**
     * @notice Emitted when assets are withdrawn
     * @param sender Who initiated the withdrawal
     * @param receiver Who receives the assets
     * @param owner Whose shares are burned
     * @param assets Amount of assets withdrawn
     * @param shares Amount of shares burned
     */
    event Withdraw(
        address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares
    );

    // ========== Errors ==========

    error ZeroAmount();
    error ZeroShares();
    error InsufficientShares();

    // ========== Constructor ==========

    /**
     * @notice Initialize the vault with an underlying asset
     * @param _asset The ERC20 token to be managed by this vault
     */
    constructor(IERC20 _asset) {
        asset = _asset;
    }

    // ========== Core Functions ==========

    /**
     * @notice Deposit assets into the vault and receive shares
     * @param assets Amount of assets to deposit
     * @return shares Amount of shares minted
     *
     * SHARE CALCULATION:
     * - First deposit: shares = assets (1:1 ratio)
     * - Subsequent: shares = assets * totalShares / totalAssets
     *
     * EXAMPLE:
     * Time 0: User deposits 100 DAI
     *   → totalAssets = 100, totalShares = 100
     *   → User gets 100 shares (1:1)
     *
     * Time 1: Vault earns 20 DAI yield
     *   → totalAssets = 120, totalShares = 100
     *   → sharePrice = 1.2 DAI per share
     *
     * Time 2: New user deposits 120 DAI
     *   → shares = 120 * 100 / 120 = 100 shares
     *   → User gets 100 shares at higher price
     */
    function deposit(uint256 assets) external returns (uint256 shares) {
        // Check for zero amount
        if (assets == 0) revert ZeroAmount();

        // Calculate shares to mint
        if (totalShares == 0) {
            // First deposit: 1:1 ratio
            shares = assets;
        } else {
            // Subsequent deposits: proportional to current share price
            // shares = assets * totalShares / totalAssets
            shares = (assets * totalShares) / totalAssets;
        }

        // Check if rounding resulted in zero shares
        if (shares == 0) revert ZeroShares();

        // Update state (Checks-Effects-Interactions pattern)
        totalAssets += assets;
        totalShares += shares;
        balanceOf[msg.sender] += shares;

        // Transfer assets from user to vault
        asset.safeTransferFrom(msg.sender, address(this), assets);

        // Emit event
        emit Deposit(msg.sender, msg.sender, assets, shares);
    }

    /**
     * @notice Withdraw assets by burning shares
     * @param shares Amount of shares to burn
     * @return assets Amount of assets withdrawn
     *
     * ASSET CALCULATION:
     * assets = shares * totalAssets / totalShares
     *
     * EXAMPLE:
     * User has 100 shares
     * totalAssets = 120 DAI, totalShares = 100
     * User withdraws all 100 shares:
     *   → assets = 100 * 120 / 100 = 120 DAI
     *   → User gets 120 DAI (20 DAI profit!)
     */
    function withdraw(uint256 shares) external returns (uint256 assets) {
        // Check for zero amount
        if (shares == 0) revert ZeroAmount();

        // Check user has enough shares
        if (balanceOf[msg.sender] < shares) {
            revert InsufficientShares();
        }

        // Calculate assets to return
        // assets = shares * totalAssets / totalShares
        assets = (shares * totalAssets) / totalShares;

        // Update state (CEI pattern)
        totalAssets -= assets;
        totalShares -= shares;
        balanceOf[msg.sender] -= shares;

        // Transfer assets to user
        asset.safeTransfer(msg.sender, assets);

        // Emit event
        emit Withdraw(msg.sender, msg.sender, msg.sender, assets, shares);
    }

    // ========== View Functions ==========

    /**
     * @notice Convert assets to shares (preview)
     * @param assets Amount of assets
     * @return shares Equivalent shares
     *
     * This is a preview function - doesn't modify state
     * Useful for UI to show "You will receive X shares"
     */
    function convertToShares(uint256 assets) public view returns (uint256 shares) {
        if (totalShares == 0) {
            return assets; // 1:1 for first deposit
        }
        return (assets * totalShares) / totalAssets;
    }

    /**
     * @notice Convert shares to assets (preview)
     * @param shares Amount of shares
     * @return assets Equivalent assets
     *
     * This is a preview function - doesn't modify state
     * Useful for UI to show "You will receive X assets"
     */
    function convertToAssets(uint256 shares) public view returns (uint256 assets) {
        if (totalShares == 0) {
            return 0;
        }
        return (shares * totalAssets) / totalShares;
    }

    /**
     * @notice Get the current share price
     * @return price Price of 1 share in terms of assets (scaled by 1e18)
     *
     * EXAMPLE:
     * totalAssets = 120 DAI
     * totalShares = 100
     * sharePrice = 120 * 1e18 / 100 = 1.2e18 (1.2 DAI per share)
     */
    function sharePrice() external view returns (uint256) {
        if (totalShares == 0) {
            return 1e18; // Initial price = 1.0
        }
        return (totalAssets * 1e18) / totalShares;
    }
}
