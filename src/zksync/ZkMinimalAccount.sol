//SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;
import {
    IAccount,
    ACCOUNT_VALIDATION_SUCCESS_MAGIC
} from "lib/foundry-era-contracts/src/system-contracts/contracts/interfaces/IAccount.sol";
import {
    Transaction,
    MemoryTransactionHelper
} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/MemoryTransactionHelper.sol";
import {
    SystemContractsCaller
} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/SystemContractsCaller.sol";
import {
    NONCE_HOLDER_SYSTEM_CONTRACT,
    BOOTLOADER_FORMAL_ADDRESS,
    DEPLOYER_SYSTEM_CONTRACT
} from "lib/foundry-era-contracts/src/system-contracts/contracts/Constants.sol";
import {
    INonceHolder
} from "lib/foundry-era-contracts/src/system-contracts/contracts/interfaces/INonceHolder.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {
    Utils
} from "lib/foundry-era-contracts/src/system-contracts/contracts/libraries/Utils.sol";
contract ZkMinimalAccount is IAccount, Ownable {
    using MemoryTransactionHelper for Transaction;
    error ZkMinimalAccount_NotEnoughBalance();
    error ZkMinimalAccount_NotFromBootLoader();
    error ZkMinimalAccount_NotFromBootLoaderOrOwner();
    error ZkMinimalAccount_ExecutionFailed();
    error ZkMinimalAccount_FailedToPay();
    modifier requireFromBootLoader() {
        if (msg.sender != BOOTLOADER_FORMAL_ADDRESS) {
            revert ZkMinimalAccount_NotFromBootLoader();
        }
        _;
    }
    modifier requireFromBootLoaderOrOwner() {
        if (msg.sender != BOOTLOADER_FORMAL_ADDRESS && msg.sender != owner()) {
            revert ZkMinimalAccount_NotFromBootLoaderOrOwner();
        }
        _;
    }
    constructor() Ownable(msg.sender) {}
    receive() external payable {}
    // 1.validateTransaction（身份验证大门）
    // 2.payForTransaction（收银台）
    // 3.executeTransaction（核心执行器）
    // 4.prepareForPaymaster（Gas 代付协调员）
    // 5.executeTransactionFromOutside（外部特殊通道）
    function validateTransaction(
        bytes32 /*_txHash*/,
        bytes32 /*_suggestedSignedHash*/,
        Transaction memory _transaction
    ) external payable requireFromBootLoader returns (bytes4 magic) {
        return _validateTransaction(_transaction);
    }

    function executeTransaction(
        bytes32 _txHash,
        bytes32 _suggestedSignedHash,
        Transaction memory _transaction
    ) external payable requireFromBootLoaderOrOwner {
        _executeTransaction(_transaction);
    }

    function executeTransactionFromOutside(
        Transaction memory _transaction
    ) external payable {}

    function payForTransaction(
        bytes32 _txHash,
        bytes32 _suggestedSignedHash,
        Transaction memory _transaction
    ) external payable requireFromBootLoader {
        bool success = _transaction.payToTheBootloader();
        if (!success) {
            revert ZkMinimalAccount_FailedToPay();
        }
    }

    function prepareForPaymaster(
        bytes32 _txHash,
        bytes32 _possibleSignedHash,
        Transaction memory _transaction
    ) external payable requireFromBootLoader {
        _transaction.processPaymasterInput();
    }

    function _validateTransaction(
        Transaction memory _transaction
    ) internal returns (bytes4 magic) {
        // 使用 zkSync 专属的“系统安全通道”拨打电话
        // 参数 1：带多少“体力”（Gas）去打这个电话？
        // gasleft() 意思是把当前剩下的 Gas 额度都分给它，uint24 只是把数字打包成要求的格式。
        // 参数 2：电话打给哪个部门？
        // 打给 NONCE_HOLDER_SYSTEM_CONTRACT，这就是 zkSync 专门管流水号的“发号中心”
        // 参数 3：打电话时要顺便塞多少钱（ETH）？
        // 我们只是去更新号码，不需要转账，所以写 0。
        // 参数 4：对接暗号（告诉对方你要办什么业务）
        // abi.encodeCall 就像个翻译器，把你想调用的函数和参数，翻译成底层能听懂的“字节码”。
        // 业务要求：调用对方的 incrementMinNonceIfEquals 方法（意思是：如果号码对得上，就把它 +1 作废）
        // 提供的参数：当前这笔交易带进来的流水号
        SystemContractsCaller.systemCallWithReturndata(
            uint24(gasleft()),
            address(NONCE_HOLDER_SYSTEM_CONTRACT),
            0,
            abi.encodeCall(
                INonceHolder.incrementMinNonceIfEquals,
                (_transaction.nonce)
            )
        );

        // 交易gas是否足够
        uint256 totalRequiredBalance = _transaction.totalRequiredBalance();
        if (totalRequiredBalance > address(this).balance) {
            revert ZkMinimalAccount_NotEnoughBalance();
        }
        // 验证签名是否本人签的
        bytes32 txHash = _transaction.encodeHash();
        address signer = ECDSA.recover(txHash, _transaction.signature);
        bool isValidSigner = signer == owner();
        if (isValidSigner) {
            magic = ACCOUNT_VALIDATION_SUCCESS_MAGIC;
        } else {
            magic = bytes4(0);
        }
        return magic;
    }

    function _executeTransaction(Transaction memory _transaction) internal {
        address to = address(uint160(_transaction.to));
        uint128 value = Utils.safeCastToU128(_transaction.value);
        bytes memory data = _transaction.data;
        if (to == address(DEPLOYER_SYSTEM_CONTRACT)) {
            uint32 gas = Utils.safeCastToU32(gasleft());
            SystemContractsCaller.systemCallWithReturndata(
                gas,
                to,
                value,
                data
            );
        } else {
            bool success;
            assembly {
                success := call(
                    gas(),
                    to,
                    value,
                    add(data, 0x20),
                    mload(data),
                    0,
                    0
                )
            }
            if (!success) {
                revert ZkMinimalAccount_ExecutionFailed();
            }
        }
    }
}
