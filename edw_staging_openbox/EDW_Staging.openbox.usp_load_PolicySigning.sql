-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_PolicySigning


CREATE PROCEDURE [openbox].[usp_load_PolicySigning]
AS  

/*************************************************************************************************
**
** 2023/Q4 Openbox DevTeam - Brent Dej, Robert McGonigle, Vladimir Savchuk, Vsevolod Posviatenko
**
*************************************************************************************************/

SET NOCOUNT ON
SET ANSI_WARNINGS OFF 
SET XACT_ABORT ON

-- variable declarations for ETL Controller logging
DECLARE @vs_process_name VARCHAR(100) ,
        @vn_last_processed_event_id BIGINT ,
        @vn_max_event_id BIGINT ,
        @vdt_process_start_datetime DATETIME ,
        @vdt_process_end_datetime DATETIME ,
        @vn_rows_processed BIGINT ,
        @vdt_data_datetime DATETIME ,
        @vs_user_message VARCHAR(8000) ,
        @vn_error INT ,
        @vn_error_severity INT ,
        @vn_error_state INT ,
        @vs_object_name VARCHAR(50)

SET @vn_error                   = 0
SET @vs_process_name            = OBJECT_SCHEMA_NAME(@@PROCID)+'.'+OBJECT_NAME(@@PROCID)
SET @vn_rows_processed          = 0
SET @vdt_process_start_datetime = CURRENT_TIMESTAMP

BEGIN TRY 
BEGIN TRANSACTION 

-- main processing logic 

TRUNCATE TABLE SRC_LLOYDS_DB.dbo.PolicySigningAll
TRUNCATE TABLE SRC_LLOYDS_DB.dbo.PolicySigningLinked
TRUNCATE TABLE SRC_LLOYDS_DB.dbo.PolicySigningCash
TRUNCATE TABLE SRC_LLOYDS_DB.dbo.PolicySigningRecon

----  'Insert Into PolicySigningLinked...'

/********************************************************************************
Populate the first versions of the signing information messages irrespective
of whether the actual payments have been received or not

*********************************************************************************/

/*******************************
Insert Intial version of LPSO
*******************************/
;WITH CTE_PolicySigningALL
AS
(
  SELECT lPolicySigningKey
    ,lPolicyLiabilityKey
    ,lPolicySectionKey
    ,lPolicyActivityKey
    ,lPolicyKey
    ,lPolicyFolderKey
    ,lTypeOfMessageDetailKey
    ,nSigningNo
    ,dtSigningDate
    ,nSigningVersion
    ,bDelinked
    ,nSigningSystemNo
    ,nSigningSystemDate
    ,dSignedLine
    ,dSignedOrder
    ,nSignedYearOfAccount
    ,dtSettlementDueDate
    ,dtActualPaymentDate
    ,lTypeOfDivisionKey
    ,lBrokerContactKey
    ,bManualSigning
    ,lTypeOfTransactionKey
    ,lTypeOfTransQualifierKey
    ,nReportingLevel
    ,lTypeOfRiskCodeKey
    ,lTypeOfFILCode2Key
    ,lTypeOfFILCode4Key
    ,lTypeOfTrustFundKey
    ,nManualSplitCode
    ,nInstalmentCode
    ,nInstalmentNumber
    ,lSettlementCurrencyKey
    ,dAmount100
    ,dAmountShare 
    ,bIsCash
  FROM
  (
    SELECT lPolicySigningKey
      ,lPolicyLiabilityKey
      ,PS.lPolicySectionKey
      ,lPolicyActivityKey
      ,lPolicyKey
      ,lPolicyFolderKey
      ,lTypeOfMessageDetailKey
      ,nSigningNo
      ,dtSigningDate
      ,nSigningVersion
      ,bDelinked
      ,nSigningSystemNo
      ,nSigningSystemDate
      ,dSignedLine
      ,dSignedOrder
      ,nSignedYearOfAccount
      ,dtSettlementDueDate
      ,dtActualPaymentDate
      ,lTypeOfDivisionKey
      ,lBrokerContactKey
      ,bManualSigning
      ,lTypeOfTransactionKey
      ,lTypeOfTransQualifierKey
      ,nReportingLevel
      ,lTypeOfRiskCodeKey
      ,lTypeOfFILCode2Key
      ,lTypeOfFILCode4Key
      ,lTypeOfTrustFundKey
      ,nManualSplitCode
      ,nInstalmentCode
      ,nInstalmentNumber
      ,lSettlementCurrencyKey
      ,dAmount100
      ,dAmountShare
      ,0 AS bIsCash
      ,ROW_NUMBER() OVER (PARTITION BY POS.lPolicySectionKey, nSigningNo ORDER by POS.lPolicySectionKey, nSigningNo, dtSigningDate DESC, nSigningVersion DESC, nSigningSystemDate DESC, nSigningSystemNo DESC) AS rownum --note lPolicySectionKey has to be in Partition by function for correction records
    FROM SRC_LLOYDS_DB.dbo.PolicySigning PS JOIN 
      (SELECT lPolicySectionKey,lOriginalPolicySectionKey FROM SRC_LLOYDS_DB.dbo.PolicySection) POS ON POS.lPolicySectionKey = PS.lPolicySectionKey
  WHERE PS.lTypeOfMessageDetailKey = 3 OR PS.bDelinked = 0
--concerned with USM messages only and not with Manual
--some messages have only one cash where lTypeOfMessageDetailKey=1 which is a manual correction  
--that also needs to be accounted
) PolicySigningDeLinked
WHERE rownum=1

UNION ALL

---Correction Records
SELECT PS.lPolicySigningKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,bManualSigning
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,nReportingLevel
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lSettlementCurrencyKey
  ,dAmount100
  ,dAmountShare
  ,0 AS bIsCash
FROM SRC_LLOYDS_DB.dbo.PolicySigning PS
  JOIN SRC_LLOYDS_DB.dbo.PolicySigningEDWCorrection PC ON PS.lPolicySigningKey = PC.lPolicySigningKey

UNION ALL

/***************************
Actual Cash: Linked where Delinked=0
**************************/

SELECT lPolicySigningKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,bManualSigning
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,nReportingLevel
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lSettlementCurrencyKey
  ,dAmount100
  ,dAmountShare
  ,bIsCash
FROM
  (
    SELECT lPolicySigningKey
      ,lPolicyLiabilityKey
      ,lPolicySectionKey
      ,lPolicyActivityKey
      ,lPolicyKey
      ,lPolicyFolderKey
      ,lTypeOfMessageDetailKey
      ,nSigningNo
      ,dtSigningDate
      ,nSigningVersion
      ,bDelinked
      ,nSigningSystemNo
      ,nSigningSystemDate
      ,dSignedLine
      ,dSignedOrder
      ,nSignedYearOfAccount
      ,dtSettlementDueDate
      ,dtActualPaymentDate
      ,lTypeOfDivisionKey
      ,lBrokerContactKey
      ,bManualSigning
      ,lTypeOfTransactionKey
      ,lTypeOfTransQualifierKey
      ,nReportingLevel
      ,lTypeOfRiskCodeKey
      ,lTypeOfFILCode2Key
      ,lTypeOfFILCode4Key
      ,lTypeOfTrustFundKey
      ,nManualSplitCode
      ,nInstalmentCode
      ,nInstalmentNumber
      ,lSettlementCurrencyKey
      ,dAmount100
      ,dAmountShare
      ,1 AS bIsCash
      ,ROW_NUMBER() OVER (PARTITION BY nsigningno ORDER by dtSigningDate DESC,nsigningversion DESC,dAmountShare DESC) AS rownum
    FROM SRC_LLOYDS_DB.dbo.PolicySigning
    WHERE bDelinked = 0
    ) v
  --WHERE rownum=1--not required for correction messages and for others with more than one cash message
  )

/**************************************
Insert from the above CTE
***************************************/
INSERT INTO SRC_LLOYDS_DB.dbo.PolicySigningAll
(
  lPolicySigningKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,bManualSigning
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,nReportingLevel
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lSettlementCurrencyKey
  ,dAmount100
  ,dAmountShare 
  ,bIsCash
)
SELECT DISTINCT
  lPolicySigningKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,bManualSigning
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,nReportingLevel
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lSettlementCurrencyKey
  ,dAmount100
  ,dAmountShare 
  ,bIsCash
FROM CTE_PolicySigningALL

/**************************************************************************************************
Update fields from PolicySection:
update from PA for exceptions,Refer email.
Also for bIsCash values to be populated from currency rate table based on the actual payment date
***************************************************************************************************/

----  'Update fields from PolicySection...'
UPDATE PS
SET 
  lOriginalPolicySectionKey = P.lOriginalPolicySectionKey,
  AccountedFromDate = PO.dtPeriodFrom,
  AccountedToDate = ISNULL(PO.dtCancel,PO.dtPeriodTo),
  --lOriginalCurrencyKey = CASE WHEN Exception.lPolicySectionKey IS NULL THEN P.lSectionPremiumCcyKey ELSE Exception.lPolicyActivityCurrencyKey END,
  --dSectionPremiumROE = CASE WHEN bIsCash=0 THEN (CASE WHEN Exception.lPolicySectionKey IS NULL THEN P.dSectionPremiumROE ELSE Exception.dROE  END)  ELSE 0 END,
  dDeductionsPC = P.dDeductionsPC,
  sSectionReference = P.sSectionReference
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PS
  INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection P ON P.lPolicySectionKey=PS.lPolicySectionKey
  INNER JOIN SRC_LLOYDS_DB.dbo.Policy PO ON P.lPolicyKey=PO.lPolicyKey

/*********************************************
Get lOriginalCurrencyKey from u1_2_additional
**********************************************/
UPDATE PS
SET
  lOriginalCurrencyKey = curr.lcurrencykey,
  dSettlementROE = Addtnl.u1_p_roe
FROM
  SRC_LLOYDS_DB.dbo.PolicySigningAll PS
  JOIN SRC_LLOYDS_DB.dbo.u1_2_additional Addtnl ON	Addtnl.u1_r_transn_key_date = PS.nSigningSystemDate AND Addtnl.u1_r_transn_key_no=PS.nSigningSystemNo
  JOIN EDW_Staging.openbox.OriginalCurrency curr ON curr.OrigCurrencyCode = Addtnl.u1_c_orig_ccy

/***********************************************
Now get the ROE
from PolicyLiability. Get the most prior ROE
************************************************/
UPDATE PS
SET 
  dSectionPremiumROE = CASE bIsCash WHEN 0 THEN PL.dLiabilityPremiumROE ELSE (SELECT TOP 1 DROE FROM SRC_LLOYDS_DB.dbo.CURRENCYROEHISTORY c WHERE c.LCURRENCYKEY=PS.lOriginalCurrencyKey AND dtActualPaymentDate BETWEEN DTACTIVEFROM AND DTACTIVETO) END
FROM 
  SRC_LLOYDS_DB.dbo.PolicySigningAll PS
  JOIN 
  (
    SELECT lPolicySectionKey,lLiabilityPremiumCcyKey,dLiabilityPremiumROE
    FROM
	    (
		    SELECT lPolicySectionKey,lLiabilityPremiumCcyKey,dLiabilityPremiumROE,
		    ROW_NUMBER() OVER (PARTITION BY lPolicySectionKey,lLiabilityPremiumCcyKey ORDER BY lPolicyLiabilityKey) AS rownum
		    FROM SRC_LLOYDS_DB.dbo.PolicyLiability PL
	    ) v
    WHERE rownum=1
  ) PL ON PS.lPolicySectionKey=PL.lPolicySectionKey AND PS.lOriginalCurrencyKey=PL.lLiabilityPremiumCcyKey

UPDATE SRC_LLOYDS_DB.dbo.PolicySigningAll 
SET 
  dSectionPremiumROE = 0.60946000 
WHERE dSectionPremiumROE IS NULL AND lPolicyKey = 1107 

UPDATE SRC_LLOYDS_DB.dbo.PolicySigningAll
SET
  dSectionPremiumROE = 1.00000000
WHERE dSectionPremiumROE IS NULL AND lPolicyKey = 1308 

UPDATE SRC_LLOYDS_DB.dbo.PolicySigningAll SET dSectionPremiumROE = 1.88779 WHERE dSectionPremiumROE is NULL 
AND  lPolicyKey = 1863

update ps
set 
  dSectionPremiumROE=dsettlementROE
from SRC_LLOYDS_DB.dbo.PolicySigningAll ps
where biscash <>0 and dSectionPremiumROE is null and lSettlementCurrencyKey = 145 --usd

update ps
set
  dSectionPremiumROE = (SELECT TOP 1 DROE FROM SRC_LLOYDS_DB.dbo.CURRENCYROEHISTORY c WHERE c.LCURRENCYKEY=PS.lOriginalCurrencyKey AND isnull(dtActualPaymentDate,dtSigningDate) BETWEEN DTACTIVEFROM AND DTACTIVETO)
from SRC_LLOYDS_DB.dbo.PolicySigningAll ps
where biscash <> 0 and dSectionPremiumROE is null and lSettlementCurrencyKey <> 145 --not usd

/*******************************************************************
delete erroneous records. Revisit this to put in exception table
******************************************************************/
DELETE FROM SRC_LLOYDS_DB.dbo.PolicySigningAll 
WHERE dSectionPremiumROE is null OR dSettlementROE is null

/************************
For Settlements in USD, the Settlement rate in signings
************************/
UPDATE SRC_LLOYDS_DB.dbo.PolicySigningAll 
SET
  dSectionPremiumROE = dSettlementROE
WHERE lSettlementCurrencyKey = 145 --USD

/***********************************************
Update 0 Signed Orders from previous messages
************************************************/
----  'Update dSignedOrder...'
UPDATE PS
SET 
  dSignedOrder = ISNULL((SELECT TOP 1 dSignedOrder FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PS1 WHERE PS1.lPolicySectionKey=PS.lPolicySectionKey and PS1.dSignedOrder <> 0),0)
  -- dAmountGrossOrig = (PS.dAmount100/PS.dSignedOrder)*PS.dSignedLine
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PS
WHERE PS.dSignedOrder = 0

/*************************************************************
Update from PolicySection if the dSignedOrder is still 0
**************************************************************/
-- rmm 3/23/13 added isnull
UPDATE PS
SET 
  dSignedOrder = ISNULL(dSignedOrderPC,0)
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PS
INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection P ON P.lPolicySectionKey = PS.lPolicySectionKey
WHERE dSignedOrder = 0

/****************************************************************
Get OriginalGrossAmount
Probably include a check for the remaining 0% dSignedOrder
*****************************************************************/
----  'Update dAmountGrossOrig...'
UPDATE SRC_LLOYDS_DB.dbo.PolicySigningAll
--SET dAmountGrossOrig=(dAmount100/dSignedOrder)*dSignedLine
SET 
  dAmountGrossOrig = (dAmount100/100)*dSignedLine,
  dAmountNetOrig = dAmountShare*dSettlementROE,
  dAmountDeductionOrig = (((dAmount100/100)*(dSignedLine))-(dAmountShare*dSettlementROE))

/***************************************************************************
Get discount%. Per Dan this should be equal to deductionsPC in most cases
This can be obtained from the signings table
*************************************************************8***************/
----  'Update dDiscountPC...'
UPDATE PS
SET
  dDiscountPC = isnull(v.u1_p_discount,0.0000000)
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PS
  JOIN
  (
    SELECT
      i3_n_2_uwdata_key,
      MAX(u1_p_discount) AS u1_p_discount
    FROM SRC_LLOYDS_DB.dbo.u1_b_values_cash TRX
      JOIN SRC_LLOYDS_DB.dbo.u1_2_additional Addtnl ON	Addtnl.u1_r_transn_key_date=TRX.u1_r_transn_key_date AND Addtnl.u1_r_transn_key_no = TRX.u1_r_transn_key_no
    GROUP BY i3_n_2_uwdata_key
  ) v ON PS.lPolicySectionKey=v.i3_n_2_uwdata_key

/*******************************
Get USD amounts
********************************/
----  'Update USD Amounts..'
UPDATE SRC_LLOYDS_DB.dbo.PolicySigningAll
SET 
  dAmountGrossUSD = (dAmountGrossOrig/dSectionPremiumROE),
  dAmountNetUSD = (dAmountNetOrig)/dSectionPremiumROE,
  dAmountDeductionUSD = dAmountDeductionOrig/dSectionPremiumROE

/*******************************************************************
Get currency codes: Can be used directly in the financial tables
********************************************************************/
UPDATE PSL
SET
  OriginalCurrencyCode = OCURR.OrigCurrencyCode,
  SettlementCurrencyCode = SCURR.OrigCurrencyCode
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PSL
  LEFT JOIN EDW_Staging.openbox.OriginalCurrency OCURR ON PSL.lOriginalCurrencyKey = OCURR.lcurrencykey
  LEFT JOIN EDW_Staging.openbox.OriginalCurrency SCURR ON PSL.lSettlementCurrencyKey = SCURR.lcurrencykey

/********************************
Bifurcate records now
********************************/
INSERT INTO SRC_LLOYDS_DB.dbo.PolicySigningCash 
(
  lPolicySigningKey
  ,lTypeOfDeductionKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lOriginalPolicySectionKey
  ,sSectionReference
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,AccountedFromDate
  ,AccountedToDate
  ,bManualSigning
  ,nReportingLevel
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lOriginalCurrencyKey
  ,OriginalCurrencyCode
  ,lSettlementCurrencyKey
  ,SettlementCurrencyCode
  ,RevenueCode
  ,RevenueCodeName
  ,dAmount100
  ,dAmountShare
  ,dSectionPremiumROE
  ,dAmountGrossOrig
  ,dAmountNetOrig
  ,dAmountGrossUSD
  ,dAmountNetUSD
  ,dAmountDeductionOrig
  ,dAmountDeductionUSD
  ,dDiscountPC
  ,dDeductionsPC
  ,dSettlementROE
  ,BankAccountDesc
)
SELECT
  lPolicySigningKey
  ,lTypeOfDeductionKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lOriginalPolicySectionKey
  ,sSectionReference
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,PSL.lTypeOfTrustFundKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,AccountedFromDate
  ,AccountedToDate
  ,bManualSigning
  ,nReportingLevel
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lOriginalCurrencyKey
  ,OriginalCurrencyCode
  ,PSL.lSettlementCurrencyKey
  ,PSL.SettlementCurrencyCode
  ,'PRM' AS RevenueCode
  ,'Premium' AS RevenueCodeName
  ,dAmount100
  ,dAmountShare
  ,dSectionPremiumROE
  ,dAmountGrossOrig
  ,dAmountNetOrig
  ,dAmountGrossUSD
  ,dAmountNetUSD
  ,dAmountDeductionOrig
  ,dAmountDeductionUSD
  ,dDiscountPC
  ,isnull(dDeductionsPC,0)
  ,dSettlementROE
  ,BA.BankAccountDesc
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll PSL
  LEFT JOIN SRC_LLOYDS_DB.lkp.LOOKUP_BANK_ACCOUNT BA ON	BA.lTypeOfTrustFundKey=PSL.lTypeOfTrustFundKey AND BA.lSettlementCurrencyKey=PSL.lSettlementCurrencyKey
WHERE bIsCash=1

/*********************************
Populate PolicySigningLinked
*********************************/
INSERT INTO SRC_LLOYDS_DB.dbo.PolicySigningLinked 
SELECT
  lPolicySigningKey
  ,lTypeOfDeductionKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lOriginalPolicySectionKey
  ,sSectionReference
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,AccountedFromDate
  ,AccountedToDate
  ,bManualSigning
  ,nReportingLevel
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lOriginalCurrencyKey
  ,OriginalCurrencyCode
  ,lSettlementCurrencyKey
  ,SettlementCurrencyCode
  ,CASE WHEN lTypeOfTransactionKey IN (4,5,8,9) THEN 'CLM' ELSE 'PRM' END AS RevenueCode---seggregate between Claim and Premium
  ,CASE WHEN lTypeOfTransactionKey IN (4,5,8,9) THEN 'Paid Claim' ELSE 'Premium' END AS  RevenueCodeName
  ,dAmount100
  ,dAmountShare
  ,dSectionPremiumROE
  ,dAmountGrossOrig
  ,dAmountNetOrig
  ,dAmountGrossUSD
  ,dAmountNetUSD
  ,dAmountDeductionOrig
  ,dAmountDeductionUSD
  ,dDiscountPC
  ,dDeductionsPC
  ,dSettlementROE
FROM SRC_LLOYDS_DB.dbo.PolicySigningAll
WHERE bIsCash=0

/******************************
Update currency difference
******************************/
UPDATE Cash
SET
  dExchangeRateDiffAmtSettCcy=ISNULL((Cash.dAmount100*Cash.dSignedOrder*Cash.dSignedLine/POWER(100,2)*((1/Cash.dsettlementROE)-(1/Linked.dsettlementROE))),0),
  dExchangeRateDiffAmtUSD=ISNULL((Cash.dAmount100*Cash.dSignedOrder*Cash.dSignedLine/POWER(100,2)*((1/Cash.dSectionPremiumROE)-(1/Linked.dSectionPremiumROE))),0)
FROM SRC_LLOYDS_DB.dbo.PolicySigningCash Cash
  JOIN SRC_LLOYDS_DB.dbo.PolicySigningLinked Linked ON  Linked.nSigningNo=Cash.nSigningNo AND Linked.lOriginalPolicySectionKey=Cash.lOriginalPolicySectionKey AND Linked.RevenueCode='PRM'

/*****************************
PolicyRecon
*****************************/
DROP TABLE IF EXISTS #Signing
SELECT
  SUM(dAmountShare) AS SigningSettlementAmount,
  SettlementCurrencyCode,
  nSigningNo,
  lOriginalPolicySectionKey,
  sSectionReference
INTO #Signing
FROM SRC_LLOYDS_DB.dbo.PolicySigningLinked
WHERE revenuecode = 'PRM'
GROUP BY SettlementCurrencyCode, nSigningNo, lOriginalPolicySectionKey, sSectionReference

DROP TABLE IF EXISTS #Cash
SELECT
  SUM(dAmountShare) AS CashSettlementAmount,
  SUM(dAmountGrossOrig) AS CashGrossOrigAmount,
  SUM(dAmountNetOrig) AS CashNetOrigAmount,
  SettlementCurrencyCode,
  OriginalCurrencyCode,
  nSigningNo,
  lOriginalPolicySectionKey,
  sSectionReference,
  MIN(dtSigningDate) AS SigningDate,
  MIN(dtActualPaymentdate) AS ActualPaymentDate,
  MIN(nSignedYearOfAccount) AS YearOfAccount,
  AVG(dsettlementROE) AS SettlementExchangeRate,
  'LR' + CONVERT(VARCHAR,lBrokerContactKey) AS BrokerCode,
  BankAccountDesc,
  lOriginalCurrencyKey
  INTO #Cash
FROM SRC_LLOYDS_DB.dbo.PolicySigningCash
GROUP BY SettlementCurrencyCode, OriginalCurrencyCode, nSigningNo, lOriginalPolicySectionKey, sSectionReference, lBrokerContactKey, BankAccountDesc, lOriginalCurrencyKey

INSERT INTO SRC_LLOYDS_DB.dbo.PolicySigningRecon
(
  lOriginalPolicySectionKey
  ,sSectionReference
  ,nSigningNo
  ,SettlementCurrencyCode
  ,CashSettlementAmount
  ,SigningSettlementAmount
  ,CashGrossOrigAmount
  ,CashNetOrigAmount
  ,OriginalCurrencyCode
  ,SettlementExchangeRateDiff
  ,SigningDate
  ,ActualPaymentDate
  ,YearOfAccount
  ,SettlementExchangeRate
  ,BrokerCode
  ,BankAccountDesc
  ,ReconCreatedDate
  ,lOriginalCurrencyKey
)
SELECT 
  C.lOriginalPolicySectionKey,
  C.sSectionReference,
  C.nSigningNo,
  C.SettlementCurrencyCode,
  C.CashSettlementAmount,
  S.SigningSettlementAmount,
  CashGrossOrigAmount,
  CashNetOrigAmount,
  C.OriginalCurrencyCode,
  (C.CashSettlementAmount-S.SigningSettlementAmount) AS SettlementExchangeRateDiff,
  C.SigningDate,
  C.ActualPaymentDate,
  C.YearOfAccount,
  C.SettlementExchangeRate,
  C.BrokerCode,
  C.BankAccountDesc,
  C.ActualPaymentDate,
  C.lOriginalCurrencyKey
FROM #Cash C
  JOIN #Signing S ON C.lOriginalPolicySectionKey=S.lOriginalPolicySectionKey AND C.nSigningNo=S.nSigningNo
WHERE C.CashSettlementAmount <> 0

/**************************************
Update Reconcreated date. This date is
used in TIRS cash only. This update is required to take care of records that are excluded
from RS_RI_CASH only because the month of actualpaymentdate is greater than the max month of the
currency in the TIRS exchange rate table. Will need to ask capita of such occurences.
***************************************/
UPDATE PSR
SET
  ReconCreatedDate = DTACTIVEFROM
FROM SRC_LLOYDS_DB.dbo.PolicySigningRecon PSR
  JOIN 
  (
    SELECT 
      lcurrencykey,
      MAX(DTACTIVEFROM) AS DTACTIVEFROM
    FROM SRC_LLOYDS_DB.dbo.CURRENCYROEHISTORY
    WHERE DTACTIVETO > DTACTIVEFROM GROUP BY lcurrencykey
  ) CROE ON CROE.LCURRENCYKEY=PSR.lOriginalCurrencyKey	
WHERE LEFT(CONVERT(VARCHAR,ReconCreatedDate,112),6) > LEFT(CONVERT(VARCHAR,CROE.DTACTIVEFROM,112),6)

/***************************
Determine deduction %
****************************/
----  'Insert deduction records...'
;WITH CTE_Deduction
AS
(
  SELECT
    Ded.lPolicySectionKey,
    Ded.RevenueCode,
    Ded.lTypeOfDeductionKey,
    case when TotalDeductionAmt = 0 then 0 else CAST((DeductionAmt*-1/TotalDeductionAmt) AS DECIMAL(18,7)) end AS DedPCT,
    Ded.RevenueCodeName
  FROM
  (
	  SELECT 
      lPolicySectionKey,
	    SUM(CASE PLD.bAddition WHEN 0 THEN (-1 * dDeductionAmountW) ELSE dDeductionAmountW END) AS TotalDeductionAmt
	  FROM  SRC_LLOYDS_DB.dbo.PolicyLiabilityDeduction PLD
	    LEFT JOIN SRC_LLOYDS_DB.dbo.TypeofDeduction TOD ON TOD.lTypeOfDeductionkey=PLD.lTypeOfDeductionKey
	  GROUP BY lPolicySectionKey
  ) TotalDed
  JOIN
  (
	  SELECT
      lPolicySectionKey,
      TOD.lTypeOfDeductionKey,
      RC.RevenueCode,
      RC.RevenueCodeName,
	    SUM(CASE TOD.bAddition WHEN 0 THEN (-1 * dDeductionAmountW) ELSE dDeductionAmountW END) AS DeductionAmt---Check this out with Dave wallace
	  FROM SRC_LLOYDS_DB.dbo.PolicyLiabilityDeduction PLD
	    LEFT JOIN SRC_LLOYDS_DB.dbo.TypeofDeduction TOD ON TOD.lTypeOfDeductionkey=PLD.lTypeOfDeductionKey
	    LEFT JOIN EDW_Staging.openbox.RevenueCode RC ON TOD.lTypeOfDeductionkey=RC.lTypeOfDeductionKey
	  GROUP BY lPolicySectionKey, TOD.lTypeOfDeductionkey, RC.RevenueCode, RC.RevenueCodeName
  ) Ded ON TotalDed.lPolicySectionKey=Ded.lPolicySectionKey
)
INSERT INTO SRC_LLOYDS_DB.dbo.PolicySigningLinked
(
  lPolicySigningKey
  ,lTypeOfDeductionKey
  ,lPolicyLiabilityKey
  ,lPolicySectionKey
  ,lPolicyActivityKey
  ,lPolicyKey
  ,lPolicyFolderKey
  ,lTypeOfMessageDetailKey
  ,nSigningNo
  ,dtSigningDate
  ,nSigningVersion
  ,bDelinked
  ,nSigningSystemNo
  ,nSigningSystemDate
  ,dSignedLine
  ,dSignedOrder
  ,nSignedYearOfAccount
  ,dtSettlementDueDate
  ,dtActualPaymentDate
  ,lTypeOfDivisionKey
  ,lBrokerContactKey
  ,bManualSigning
  ,lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey
  ,nReportingLevel
  ,lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey
  ,nManualSplitCode
  ,nInstalmentCode
  ,nInstalmentNumber
  ,lSettlementCurrencyKey
  ,dAmount100
  ,dAmountShare
  ,lOriginalPolicySectionKey
  ,AccountedFromDate
  ,AccountedToDate
  ,lOriginalCurrencyKey
  ,dSectionPremiumROE
  ,dAmountGrossOrig			
  ,dAmountGrossUSD					
  ,dAmountNetOrig						
  ,dAmountNetUSD
  ,dDiscountPC
  ,dDeductionsPC
  ,sSectionReference
  ,RevenueCode
  ,RevenueCodeName
  ,dAmountDeductionOrig
  ,dAmountDeductionUSD
  ,OriginalCurrencyCode
  ,SettlementCurrencyCode
)
SELECT 
  lPolicySigningKey					  = PS.lPolicySigningKey
  ,lTypeOfDeductionKey				= Ded.lTypeOfDeductionKey
  ,lPolicyLiabilityKey				= PS.lPolicyLiabilityKey
  ,lPolicySectionKey					= PS.lPolicySectionKey	
  ,lPolicyActivityKey					= PS.lPolicyActivityKey
  ,lPolicyKey							    = PS.lPolicyKey
  ,lPolicyFolderKey					  = PS.lPolicyFolderKey
  ,lTypeOfMessageDetailKey		= PS.lTypeOfMessageDetailKey
  ,nSigningNo							    = PS.nSigningNo
  ,dtSigningDate						  = PS.dtSigningDate
  ,nSigningVersion					  = PS.nSigningVersion	
  ,bDelinked							    = PS.bDelinked
  ,nSigningSystemNo					  = PS.nSigningSystemNo
  ,nSigningSystemDate					= PS.nSigningSystemDate
  ,dSignedLine						    = PS.dSignedLine
  ,dSignedOrder						    = PS.dSignedOrder
  ,nSignedYearOfAccount				= PS.nSignedYearOfAccount
  ,dtSettlementDueDate				= PS.dtSettlementDueDate
  ,dtActualPaymentDate				= PS.dtActualPaymentDate
  ,lTypeOfDivisionKey					= PS.lTypeOfDivisionKey
  ,lBrokerContactKey					= PS.lBrokerContactKey
  ,bManualSigning						  = PS.bManualSigning
  ,lTypeOfTransactionKey			= PS.lTypeOfTransactionKey
  ,lTypeOfTransQualifierKey		= PS.lTypeOfTransQualifierKey
  ,nReportingLevel					  = PS.nReportingLevel
  ,lTypeOfRiskCodeKey					= PS.lTypeOfRiskCodeKey
  ,lTypeOfFILCode2Key					= PS.lTypeOfFILCode2Key
  ,lTypeOfFILCode4Key					= PS.lTypeOfFILCode4Key
  ,lTypeOfTrustFundKey				= PS.lTypeOfTrustFundKey
  ,nManualSplitCode					  = PS.nManualSplitCode
  ,nInstalmentCode					  = PS.nInstalmentCode
  ,nInstalmentNumber					= PS.nInstalmentNumber
  ,lSettlementCurrencyKey			= PS.lSettlementCurrencyKey
  ,dAmount100							    = (Ded.DedPCT*dAmountDeductionOrig*dSignedOrder)/dSignedLine
  ,dAmountShare						    = Ded.DedPCT*dAmountDeductionOrig
  ,lOriginalPolicySectionKey	= PS.lOriginalPolicySectionKey
  ,AccountedFromDate					= PS.AccountedFromDate
  ,AccountedToDate					  = PS.AccountedToDate
  ,lOriginalCurrencyKey				= PS.lOriginalCurrencyKey
  ,dSectionPremiumROE					= PS.dSectionPremiumROE
  ,dAmountGrossOrig					  = Ded.DedPCT*dAmountDeductionOrig
  ,dAmountGrossUSD					  = Ded.DedPCT*dAmountDeductionUSD
  ,dAmountNetOrig						  = Ded.DedPCT*dAmountDeductionOrig---same as grossorig. Is not used in financials
  ,dAmountNetUSD						  = Ded.DedPCT*dAmountDeductionUSD				
  ,dDiscountPC						    = Ded.DedPCT*100
  ,dDeductionsPC						  = Ded.DedPCT*100										
  ,sSectionReference					= PS.sSectionReference
  ,RevenueCode						    = Ded.RevenueCode
  ,RevenueCodeName					  = Ded.RevenueCodeName
  ,dAmountDeductionOrig				= 0
  ,dAmountDeductionUSD				= 0
  ,OriginalCurrencyCode				= PS.OriginalCurrencyCode
  ,SettlementCurrencyCode			= PS.SettlementCurrencyCode
FROM SRC_LLOYDS_DB.dbo.PolicySigningLinked PS
  JOIN  CTE_Deduction Ded ON Ded.lPolicySectionKey=PS.lPolicySectionKey
WHERE lTypeOfTransactionKey IN (1,2,3)---Deductiontype only for Direct premiums
-- end main processing

-- Gather info for etl_controller logging
SET @vn_rows_processed          = ROWCOUNT_BIG()
SET @vn_last_processed_event_id = SCOPE_IDENTITY()
SET @vdt_process_end_datetime   = CURRENT_TIMESTAMP
SET @vn_max_event_id            = ISNULL(@vn_last_processed_event_id, @vn_max_event_id)
SET @vdt_data_datetime          = @vdt_process_start_datetime

-- Update etl_controller, flag SUCCESS
EXEC etl.dbo.update_etl_controller @ps_process_name            = @vs_process_name,
                                    @pn_rows_processed          = @vn_rows_processed,
                                    @pdt_data_datetime          = @vdt_data_datetime,
                                    @pdt_process_start_datetime = @vdt_process_start_datetime,
                                    @pdt_process_end_datetime   = @vdt_process_end_datetime,
                                    @pn_error_number            = @vn_error, 
                                    @ps_comment                 = NULL,
                                    @pn_max_processed_event_id  = @vn_max_event_id

COMMIT TRANSACTION;					
END TRY

BEGIN CATCH

  IF @@TRANCOUNT > 0
      BEGIN
        ROLLBACK TRANSACTION;
      END

  -- Gather info for etl_controller logging
  SET @vn_error                 = ERROR_NUMBER()
  SET @vdt_process_end_datetime = CURRENT_TIMESTAMP
  SET @vs_user_message          = ERROR_MESSAGE()

  -- Update etl_controller, flag FAILURE
  EXEC etl.dbo.update_etl_controller @ps_process_name            = @vs_process_name,
                                      @pn_rows_processed          = @vn_rows_processed,
                                      @pdt_process_start_datetime = @vdt_process_start_datetime,
                                      @pdt_data_datetime          = @vdt_data_datetime,
                                      @pdt_process_end_datetime   = @vdt_process_end_datetime,
                                      @pn_error_number            = @vn_error, 
                                      @ps_comment                 = @vs_user_message,
                                      @pn_max_processed_event_id  = @vn_max_event_id

  -- Log FAILURE in error_log table 
  EXEC etl.dbo.insert_error_log @process_name = @vs_process_name,
                                @object_name  = @vs_object_name, 
                                @user_message = @vs_user_message,
                                @status       = 0, 
                                @remedy       = 'Contact EDW2 team'

  -- Raise error to SQL Agent
  SET @vn_error_severity = ERROR_SEVERITY()
  SET @vn_error_state = ERROR_STATE()
  RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state )

END CATCH

