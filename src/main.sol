// SPDX-License-Identifier: MIT

// Layout of the contract file:
// version
// imports
// errors
// interfaces, libraries, contract

// Inside Contract:
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions

import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import {ERC1155Burnable} from "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Burnable.sol";

pragma solidity ^0.8.28;

contract EventManager /* is ERC1155, ERC1155Burnable */ {
    ////////////////////////////////////
    /////                          /////
    /////      Custom Errors       /////
    /////                          /////
    ////////////////////////////////////
    error EventManager__OwnableUnauthorizedAccount(address account);
    error EventManager__CanNotAssignRoleToOwner();
    error EventManager__TeamMemberNotFoundOrRemoved(address member);

    //////////////////////////////////////
    /////                            /////
    /////      Type Declarations     /////
    /////                            /////
    //////////////////////////////////////
    struct Event {
        string name;
        string description;
        uint256 duration; // indicates how many time the event will take after it running to end.
        string folderUri;
        uint256 maxParticipations;
        EventCategories category;
        EventStates state;
    }

    enum EventStates {
        UNDEFINED,
        BOOKINGS,
        HOLD,
        RUNNING,
        CANCELLED,
        ENDED
    }

    enum EventCategories{
        Undefined, // 0
        Competitive, // 1
        Entertainment, // 2
        Social, // 3
        Educational // 4
    }

    enum OrgRoles{
        Removed, // 0
        EventPlanner, // 1
        FundManager, // 2
        SeniorExecutor, // 3
        JuniorExecutor // 4
    }

    ////////////////////////////////////
    /////                          /////
    /////      State Variables     /////
    /////                          /////
    ////////////////////////////////////
    address private immutable I_OWNER;
    mapping(address teamMember => OrgRoles role) private members;
    Event[] private events;

    ////////////////////////////////////
    /////                          /////
    /////         modifiers        /////
    /////                          /////
    ////////////////////////////////////
    modifier onlyOwner(){
        if (_msgSender() != I_OWNER) {
            revert EventManager__OwnableUnauthorizedAccount(_msgSender());
        }
        _;
    }

    modifier onlyMembers(address _member) {
        if (members[_member] == OrgRoles(0)){
            revert EventManager__TeamMemberNotFoundOrRemoved( _member);
        }
        _;
    }

    ////////////////////////////////////
    /////                          /////
    /////        Constructor       /////
    /////                          /////
    ////////////////////////////////////
    constructor() /* ERC1155("Event Managements") */ {
        I_OWNER = _msgSender();
    }

    /////////////////////////////////////////////////
    /////                                       /////
    /////      Organization Internal Funcs      /////
    /////                                       /////
    /////////////////////////////////////////////////
    function addTeamMember(address _member, uint256 _role) external onlyOwner { // also use this function to set roles second time to any existing team member.
        if (_member != I_OWNER) {
            members[_member] = OrgRoles(_role);
        } else {
            revert EventManager__CanNotAssignRoleToOwner();
        }
    }

    function addEvent(string memory _name, string memory _desc, string memory _folderUri, uint256 _duration, uint256 _category, uint256 _maxParticipation) onlyMembers(msg.sender) external {
        events.push(Event(_name, _desc, _duration * 1 hours,_folderUri,  _maxParticipation, EventCategories(_category), EventStates(1)));
    }


    ////////////////////////////////////
    /////                          /////
    /////      Getter Funcs        /////
    /////                          /////
    ////////////////////////////////////
    function memberRole(address _member) external view /* onlyMembers(msg.sender) */ returns(OrgRoles){
        return members[_member];
    }

    function getEvent(uint256 index) external view returns(Event memory){
        return events[index];
    }

    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }
}
