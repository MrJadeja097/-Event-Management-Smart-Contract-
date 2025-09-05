// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Pausable.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Burnable.sol";

contract MyToken is ERC1155, Ownable, ERC1155Pausable, ERC1155Burnable {

    error ERC1155ZeroAmount();

    mapping(address owner => mapping (address operator =>mapping (uint256 tokenId => uint256 amount))) private _operatorsCustomApprovals;
    constructor() ERC1155("Jadeja") Ownable(msg.sender) {}

    function setURI() public onlyOwner {
        _setURI("https://ipfs.io/ipfs/bafybeifizx6ng6re53lwnz32hzyt6rcivp4euemkhonykwrg4yzcipspaa/0.json");
    }

    function pause() public onlyOwner {
        _pause();
    }


    function unpause() public onlyOwner {
        _unpause();
    }

    function mint(address account, uint256 id, uint256 amount, bytes memory data)
    public

    {
        _mint(account, id, amount, data);
    }

    function mintBatch(address to, uint256[] memory ids, uint256[] memory amounts, bytes memory data)
    public

    {
        _mintBatch(to, ids, amounts, data);
    }

    // The following functions are overrides required by Solidity.

    function _update(address from, address to, uint256[] memory ids, uint256[] memory values)
    internal
    override(ERC1155, ERC1155Pausable)
    {
        super._update(from, to, ids, values);
    }

    function setCustomApprovals(address _operator, uint256 _tokenId, uint256 _amount) external {
        if (_operator == address(0)) revert ERC1155InvalidOperator(_operator);
        if (_amount == 0) revert ERC1155ZeroAmount();
        if (balanceOf(msg.sender, _tokenId) < _amount) revert ERC1155InsufficientBalance(msg.sender, balanceOf(msg.sender, _tokenId), _amount, _tokenId);

        _operatorsCustomApprovals[msg.sender][_operator][_tokenId] = _amount;
    }

    function transferFromCustomeApprovals(address from, address to, uint256 _tokenId, uint256 _amount) external {
        if (from == address(0)) revert ERC1155InvalidReceiver(from);
        if (to == address(0)) revert ERC1155InvalidSender(to);
        if (_amount == 0) revert ERC1155ZeroAmount();

        if (_operatorsCustomApprovals[from][msg.sender][_tokenId] < _amount) revert ERC1155InsufficientBalance(msg.sender, _operatorsCustomApprovals[from][msg.sender][_tokenId], _amount, _tokenId);

        (uint256[] memory ids, uint256[] memory values) = _asSingletonArrays(_tokenId, _amount);
        _update(from, to, ids, values);
        _operatorsCustomApprovals[from][msg.sender][_tokenId] -= _amount;
    }

    function getCustomeApporvals(address _owner, address _operator, uint256 _tokenId) external view returns(uint256) {
        return _operatorsCustomApprovals[_owner][_operator][_tokenId];
    }
}